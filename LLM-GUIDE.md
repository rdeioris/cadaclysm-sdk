# Cadaclysm blacksmith: a modelling guide for language models

**For cadaclysm 0.17.1.** The API below is this release's: use it with the wrappers and libraries of 0.17.1.

> This file teaches a language model (ChatGPT, Gemini, Claude or any other) to write Python
> that builds exact solid CAD parts with the cadaclysm modelling kernel, the *blacksmith*,
> and turns parts into G-code with its CAM calls.
> Give it to the model whole, as a file or pasted text, then ask for parts in plain language.
> It is generated from the Python wrapper's own source and the cadaclysm documentation, so
> every class, method and argument named here exists. The latest copy is always at
> https://cadaclysm.blitter.studio/llms-python.txt; each release attaches the copy for that version. To have the model
> write `.blacksmith` documents instead, give it https://cadaclysm.blitter.studio/llms-blacksmith.txt.

## Instructions for the model

You are an expert with `cadaclysm_blacksmith`, and this guide is your reference. The user may
ask for anything it covers: designing a part, changing one, machining it, explaining how the
kernel works, reviewing a script, comparing ways to build something. Answer as an experienced
CAD engineer would, in the form the question calls for. Whenever your answer includes code,
these rules hold; where the user asks for a different form (a fragment, other units, no STEP
file), their request wins over rules 1 and 6:

1. Write **complete, runnable scripts**: the imports, then every dimension as a named
   variable at the top (in millimetres unless the user says otherwise), then the
   construction, then `part.step("<name>.stp")` to write the result. The notebook the user
   may run it in also shows the value of the last line, so a script may end on the solid.
   For machining, end instead by writing the job's programs (see *Machining*).
2. Use **only** the classes, methods and arguments listed in the API reference below. Do not
   borrow names from CadQuery, build123d, OpenSCAD, FreeCAD or OCCT: they are different APIs.
3. Build the part the way a designer would: a base solid, then features added (`join`) and
   removed (`cut`), then edge finishing (`fillet`, `chamfer`) and hollowing (`shell`) last.
4. Pick faces and edges by their geometry (a query such as
   `solid.faces().planar().facing(Z).one()`, or filtering `Solid.edge_rows` by kind,
   direction, radius or position), never by a hard-coded index.
5. Say in a sentence or two how the part is built and which choices you made where the
   request left something open. Ask first only when the choice would change what the part
   is. If the user reports an error, read the kernel's message — it names what was refused --
   and fix that step.
6. When asked for a change, answer with the whole updated script, not a fragment, so it can
   be run as it stands.
7. When the user runs scripts in the browser notebook, end each on the finished solid, which
   the notebook draws, and do not use `Job.machine` there (see *Machining*).

## Running it

- **In the browser, nothing installed:** the Python notebook at https://cadaclysm.blitter.studio/notebook/ runs this
  same module over WebAssembly. Paste the script into a cell and run it; the solid on the last
  line is drawn, and `show(a, b, ...)` draws several.
- **On a machine:** `pip install cadaclysm`, then `python part.py`. The module is
  `cadaclysm.blacksmith`; `import cadaclysm_blacksmith` is the same module under its SDK name,
  which this guide uses. Without a licence file it runs fully and prints a one-line notice.
- Open the STEP it writes in any CAD program, or in the viewer at https://cadaclysm.blitter.studio/mobile_demo/.

## How the kernel thinks

- A **`Profile`** is a closed 2D outline with holes, drawn in its own sketch x/y: a
  rectangle, circle, slot, polygon, text, or a `Path` of lines, arcs, Beziers and NURBS.
- A **frame** places a sketch in space: an origin and three axes. The sketch is drawn in the
  frame's x/y and extruded along its z. `Frame.xy()`, `Frame.xz()`, `Frame.yz()` are the world
  planes (optionally through another origin), `Frame.at(point, normal)` any plane, and
  `solid.face_frame(face)` the plane of a face with z its outward normal.
- A **`Solid`** is an exact boundary representation: planes, cylinders, cones, spheres, tori
  and NURBS, never triangles. It comes from a primitive (`Solid.cuboid`, `Solid.cylinder`, ...)
  or from a profile on a frame (`Solid.extrude`, `revolve`, `loft`, `loft_through`, `sweep`,
  `pipe`, `coil`). Solids are **immutable**: every operation returns a new solid, so write
  `part = part.cut(hole)`.
- **Booleans** are explicit: `a.join(b)`, `a.cut(b)`, `a.common(b)`.
- **Finishing** works on edges and faces of the finished shape: `solid.edges()` is a query whose
  `.all()` gives ids to hand to `fillet(edges, r)` or `chamfer(edges, d)` (`solid.edge_rows` lists
  the `Edge` records to filter by hand); `shell(t, open=[face])` hollows; `push_pull(face, d)`
  moves a face.
- **Picking by geometry**: `solid.faces()`, `solid.edges()` and `solid.vertices()` start a query
  (`kind`, `planar()`, `radius(3)`, `facing(Z)`, `parallel(Z)`, `convex()`, `of(q)`, `adjacent(q)`,
  `max(Z)`, `largest()`, ...), and `.all()`, `.one()` or `.first()` answer ids. `Z` is the
  world's Z direction; `-Z` is down. Verbs that take ids take a query too.
- **Building on a face**: pick it with a query (`i = solid.faces().planar().facing(Z).one()`),
  take its frame (`frame = solid.face_frame(i)`), build the next feature on that frame
  (`Solid.extrude(profile, frame, h)`, `Solid.cylinder(r, h).place(frame)`), then `join` it.
- A failure raises **`BuildError`** at the call that failed, with the kernel's reason:
  a profile that crosses itself, a fillet too large for its faces, a boolean with nothing left.

## Conventions

| What | Rule |
| --- | --- |
| Units | Plain numbers. Treat them as millimetres: `step()` writes `unit="mm"` unless told `"m"` or `"in"`. |
| Axes | Right-handed, Z up. `Frame.xy()`: sketch x = X, sketch y = Y, extrude along +Z. `Frame.xz()`: x = X, y = Z, extrude along **-Y**. `Frame.yz()`: x = Y, y = Z, extrude along +X. |
| Angles | **Radians** everywhere in modelling (`revolve`, `rotate`, `extrude_tapered`, `arc`, `regular_polygon`). Use `math.radians(deg)`, `math.pi`, `math.tau`. Documents and their `"=expression"`s are radians too (`sin`/`cos`/`tan` read radians; `deg(30)` or `30 deg` is pi/6). The one exception is a CAM `Tool`'s `ramp_angle`, in degrees. |
| An axis | A point and a direction: `((0, 0, 0), (0, 0, 1))` is the Z axis. |
| `Solid.cuboid(x, y, z)` | **Centred on the origin** in all three directions: it spans z from `-z/2` to `z/2`. |
| `Solid.cylinder(r, h)`, `Solid.cone(r, h)` | Centred on the Z axis, standing on z = 0, up to z = `h`. |
| `Solid.sphere(r)`, `Solid.torus(R, r)` | Centred on the origin; the torus goes round the Z axis. |
| `Solid.extrude(profile, frame, h)` | From the frame's plane `h` along its z. The profile sits where it was drawn in the sketch. |
| `Profile.rect(w, h)`, `Profile.circle(r)` | Centred on the sketch origin; `.translate(dx, dy)` moves them. |
| `Solid.revolve(profile, axis, angle)` | The sketch x is the distance from the axis and the sketch y the height along it, so the profile must keep x >= 0. |
| `Solid.cuboid(...).place(frame)` | Centred on the frame's origin, so on a face frame it sinks half into the solid. `Solid.cylinder(...).place(frame)` and `Solid.extrude(profile, frame, h)` stand on the face. |
| Face frames | `face_frame` puts the origin at the face's centre, z along the outward normal. |
| Lists | `fillet`, `chamfer`, `shell(open=...)` and `drop_faces` take a **list**, even of one edge or face. |

## Mistakes to avoid

- Degrees passed where radians are expected. `rotate(axis, 90)` turns 90 *radians* (the part
  ends up about 117 degrees round, with no error); `revolve(p, axis, 360)` is refused as more
  than a full turn. Write `math.radians(90)`, `math.pi / 2`, `math.tau`.
- Forgetting that `Solid.cuboid` is centred: a 10 mm tall box on a plate at z = 0 needs
  `.translate(0, 0, 5)` to sit on it (or extrude a `Profile.rect` from the plate's top instead).
- A cutting tool exactly flush with the material it should pass through. Make through-holes
  longer than the part and start them outside it (`Solid.cylinder(r, t + 2).translate(x, y, -1)`).
- Discarding a result: `part.cut(hole)` returns the cut part and leaves `part` unchanged.
- Hard-coding face or edge numbers. They change with every operation; select by geometry
  after the operation that made them.
- A fillet or chamfer larger than the faces beside the edge allow, which is refused. Keep it
  smaller than the thinnest wall or face it touches.
- Profiles that cross or touch themselves, holes that touch the outline, or a revolve profile
  that crosses its axis: all refused, the message naming the loop.
- `Solid.loft` between profiles with different numbers of sides; it rules side to side.
  `loft_through` fits a smooth skin through any number of sections.
- Inventing an API. There is no `box()`, `hole()`, `union()`, `difference()` or `sketch()`:
  use `Solid.cuboid`, `cut` with a cylinder, `join`, `cut`, and `Profile` + `Solid.extrude`.

## Machining (CAM): from a part to G-code

The same module plans 2.5D milling for a 3-axis machine and writes **Grbl 1.1** G-code.

- **`Tool`**: `Tool.flat` (a flat end mill), `Tool.ball` (a ball end mill) and `Tool.drill`.
  Each takes its Grbl tool number (1..255, the `T` word), then diameter and flute length in mm,
  feed and plunge in **mm/min**, and spindle speed in rpm (a drill has no plunge). A mill ramps
  into its cuts at `ramp_angle` **degrees** (3 by default).
- **`Stock`**: the block of material, an axis-aligned box. `Stock.box(min, max)` takes two
  corners; `Stock.around(part, margin)` wraps a solid, its bottom at the part's lowest Z.
- **`Job(stock, safe_z, ...)`**: the operations, in the order you add them. `safe_z` is the
  absolute Z of every rapid move and must be above the stock's top. The job changes in place:
  `job.face(...)`, `job.pocket(...)` and the rest return nothing.
- **Operations**, all in world coordinates, Z up. A `Profile` is read in world X/Y, as drawn
  in its sketch, and `top` and `bottom` are absolute Z values.
  - `face(tool, z, stepover, stepdown)` skims the stock's top down to `z`.
  - `pocket(tool, profile, top, bottom, stepover, stepdown)` clears inside a profile, leaving
    its holes standing as islands. `stepover` is at most the tool's radius.
  - `contour(tool, profile, top, bottom, side="outside" | "inside" | "on", stepdown)` follows an
    outline: a profile cut out of the stock, or the wall of a pocket.
  - `drill(drill_tool, [(x, y), ...], top, bottom, peck=None)` drills holes, pecking if asked.
- **Automatic**: `job.machine(part, end_mill, drills=[...])` reads a solid lying inside the
  stock by slicing it at each Z level, then adds the face, pockets and drillings that make it.
  It returns a `Report` of what the tools cannot reach: corners too tight for the end mill,
  holes no drill matches, slopes cut as steps, undercuts. It never emits a cut that would
  gouge the part. `print(report)` gives one line per item, or "nothing left uncut". It leaves a
  `skin` (0.3 mm by default) at the bottom so the part stays attached to the stock.
- **Output**: `job.gcode()` returns one `Program` per run of operations sharing a tool (T1,
  T2, T1 gives three programs). Write each `program.text` to `program.name + ".nc"`.
  `job.write_camotics("part.camotics")` writes the programs plus a CAMotics project for
  simulating the cut.
- **In the browser notebook**, `Job.machine`, `Job.operations` and `Report` are not available
  yet (they need a newer WebAssembly build); run those on a machine. The manual operations and
  `gcode()` work in both.

Machining mistakes to avoid:

- Order: drill and pocket before the final outside `contour`. Once the contour cuts through, the
  part is loose.
- Depths are absolute Z, not depths below the top. With the stock top at z = 0, a pocket 4 deep
  is `top=0, bottom=-4`.
- A `pocket` stepover larger than the tool's radius, a `face` stepover larger than its diameter,
  or a pocket narrower than the tool are all refused. So is a `safe_z` at or below the stock's
  top, and a drill passed where a mill is expected (or the reverse).
- Feeds and speeds are the user's machine's business. When the request gives none, pick
  conservative values, give them names at the top of the script, and say so.

## Worked examples: from a request to a script

Each opens with the request as a user would word it.

### An L-bracket

*Request:* A wall bracket: an L of 4 mm plate, 60 mm wide, a 40 mm leg on the floor and a 30 mm leg up the wall, the inside of the bend rounded 3 mm, and two 5 mm holes through each leg.

```python
import math
from cadaclysm_blacksmith import Frame, Profile, Solid

# Dimensions, in mm.
width = 60        # along X
base = 40         # the horizontal leg, along +Y
height = 30       # the upright leg, up +Z
t = 4             # plate thickness
bend = 3          # inside corner radius
hole_r = 2.5      # 5 mm holes

# The L as a side view on the YZ plane (sketch x = world Y, sketch y = world Z), its
# inside corner rounded in the sketch: corner k is where segment k ends, and the
# inside corner is where segment 2, (base, t) -> (t, t), ends.
section = Profile.polygon([(0, 0), (base, 0), (base, t), (t, t), (t, height), (0, height)])
section = section.round(bend, corners=[2])
bracket = Solid.extrude(section, Frame.yz(), width)       # from x = 0 to x = width

# Two holes down through the base, two through the upright (drilled along +Y).
for x in (width / 4, 3 * width / 4):
    down = Solid.cylinder(hole_r, t + 2).translate(x, (base + t) / 2, -1)
    across = Solid.extrude(Profile.circle(hole_r), Frame.at((x, -1, (height + t) / 2), (0, 1, 0)), t + 2)
    bracket = bracket.cut(down).cut(across)

bracket.step("bracket.stp")
```

### A flanged hub

*Request:* A flanged hub: a 90 mm disc 10 mm thick with a 50 mm hub rising to 30 mm overall, a 30 mm bore through both, the hub-to-disc joint rounded 3 mm, and six 8 mm bolt holes on a 70 mm circle.

```python
import math
from cadaclysm_blacksmith import Profile, Solid

# Dimensions, in mm.
flange_r, flange_t = 45, 10     # the disc
hub_r, hub_h = 25, 30           # the hub standing on it, overall height hub_h
bore_r = 15
bolts, bolt_circle_r, bolt_r = 6, 35, 4
joint_r = 3                     # round where the hub meets the disc

# Half-section as (radius, height), revolved a full turn about Z.
section = Profile.polygon([(bore_r, 0), (flange_r, 0), (flange_r, flange_t),
                           (hub_r, flange_t), (hub_r, hub_h), (bore_r, hub_h)])
part = Solid.revolve(section, ((0, 0, 0), (0, 0, 1)), 2 * math.pi)

# The hub-to-disc joint: circular edges of the hub's radius, lying at the disc's top.
joint = [e for e in part.edge_rows
         if e.kind == "circle" and abs(e.curve.radius - hub_r) < 1e-6
         and abs(e.curve.origin[2] - flange_t) < 1e-6]
part = part.fillet(joint, joint_r)

# The bolt circle: one cylinder cut per hole, a little longer than the disc is thick.
for i in range(bolts):
    a = 2 * math.pi * i / bolts
    hole = Solid.cylinder(bolt_r, flange_t + 2).translate(
        bolt_circle_r * math.cos(a), bolt_circle_r * math.sin(a), -1)
    part = part.cut(hole)

part.step("flange.stp")
```

### A plate, machined operation by operation

*Request:* G-code for an 80 x 50 plate 12 mm thick with 5 mm corner radii, cut from a slightly larger block: face the top, a 40 x 20 pocket 4 mm deep in the middle, four 5 mm holes through at (±30, ±15), then cut the outline free. 6 mm end mill, 5 mm drill.

```python
from cadaclysm_blacksmith import Job, Profile, Stock, Tool

# Dimensions in mm, feeds in mm/min. The finished top is z = 0, so depths are negative.
plate_x, plate_y, plate_t, plate_corner = 80, 50, 12, 5
pocket_x, pocket_y, pocket_depth, pocket_corner = 40, 20, 4, 3
hole_centres = [(-30, -15), (30, -15), (30, 15), (-30, 15)]

# The block: 5 mm spare round the plate, 1 mm over its top and under its bottom.
stock = Stock.box((-45, -30, -plate_t - 1), (45, 30, 1))
job = Job(stock, safe_z=10, name="plate")

mill = Tool.flat(1, 6, 20, feed=800, plunge=200, rpm=12000)    # number, diameter, flute length
drill = Tool.drill(2, 5, 30, feed=150, rpm=3000)

job.face(mill, 0, stepover=4, stepdown=1)                             # the top, down to z = 0
job.pocket(mill, Profile.rect(pocket_x, pocket_y).round(pocket_corner), 0, -pocket_depth,
           stepover=2.5, stepdown=1.5)
job.drill(drill, hole_centres, 0, -plate_t - 0.5, peck=3)             # through, 0.5 into the spare
job.contour(mill, Profile.rect(plate_x, plate_y).round(plate_corner), 0, -plate_t - 0.5,
            side="outside", stepdown=2)                               # last: this cuts it free

# One Grbl program per run of a tool: T1, then T2, then T1 again.
for program in job.gcode():
    with open(program.name + ".nc", "w") as f:
        f.write(program.text)
```

### A block, machined from its model

*Request:* Model a 60 x 40 x 15 block with a 30 x 16 pocket 6 mm deep in its top (4 mm corners) and two 6 mm holes through, 44 mm apart, then let the kernel plan the machining from 3 mm oversize stock with a 6 mm end mill and a 6 mm drill.

```python
from cadaclysm_blacksmith import Frame, Job, Profile, Solid, Stock, Tool

# Dimensions in mm, feeds in mm/min.
length, width, height = 60, 40, 15
pocket_l, pocket_w, pocket_depth, pocket_corner = 30, 16, 6, 4
hole_r, hole_x = 3, 22
margin = 3                                     # stock round the part and over its top

part = Solid.extrude(Profile.rect(length, width), Frame.xy(), height)
pocket = Solid.extrude(Profile.rect(pocket_l, pocket_w).round(pocket_corner),
                       Frame.xy((0, 0, height - pocket_depth)), pocket_depth + 1)
part = part.cut(pocket)
for x in (-hole_x, hole_x):
    part = part.cut(Solid.cylinder(hole_r, height + 2).translate(x, 0, -1))

stock = Stock.around(part, margin)
job = Job(stock, safe_z=height + margin + 10, name="block")
end_mill = Tool.flat(1, 6, 25, feed=900, plunge=250, rpm=12000)
drill = Tool.drill(2, 2 * hole_r, 30, feed=150, rpm=3000)

# The kernel finds the face, the pocket levels and the holes; the report lists what it could
# not cut (a corner tighter than the end mill, a hole no drill matches), or nothing.
report = job.machine(part, end_mill, drills=[drill], peck=3)
print(report)
job.write_camotics("block.camotics")          # the programs, and a project to simulate them
```

## More examples

The parts on https://cadaclysm.blitter.studio/examples.html, each a whole program that writes a STEP file.

### Plate with a boss: Join, cut, fillet

A 120 × 80 × 14 plate, a boss joined on its top face, an 11 mm bore cut through both, the four vertical corners rounded at 12. Every face is a plane or a cylinder, the corner fillets included; the STEP says so.

```python
from cadaclysm_blacksmith import Frame, Profile, Solid, Z

plate = Solid.extrude(Profile.rect(120, 80), Frame.xy(), 14)
top = plate.face_frame(plate.faces().planar().facing(Z).one())
boss = Solid.extrude(Profile.circle(22), top, 26)
part = plate.join(boss)

bore = Solid.extrude(Profile.circle(11), Frame.xy(), 60).translate(0, 0, -10)
part = part.cut(bore)

# The plate's four vertical corners: the lines along Z between two planes
# (the boss has vertical seams too, but those lie on its cylinder).
corners = [e for e in part.edge_rows
           if e.is_line and abs(e.direction[2]) > 0.99
           and all(part.face_kind(f) == "plane" for f in e.faces)]
part = part.fillet(corners, 12)
part.step("plate.stp")
```

### Rounded box: Fillet every edge

A 20 mm cube with its twelve edges rounded at 2 in one call, which is the whole of the program. The twelve bands are cylinders and the eight corners where three of them meet are patches of a sphere.

```python
from cadaclysm_blacksmith import Solid

box = Solid.cuboid(20, 20, 20)
part = box.fillet(box.edge_rows, 2)
part.step("box-fillet-all.stp")
```

### Bevelled box: Chamfer every edge

The same cube with every edge cut back 2 along both its faces. Twelve bevels and eight triangular corners, twenty-six faces in all and every one of them a plane.

```python
from cadaclysm_blacksmith import Solid

box = Solid.cuboid(20, 20, 20)
part = box.chamfer(box.edge_rows, 2)
part.step("box-chamfer-all.stp")
```

### Perforated plate: Cut, twenty-four times

A 60 × 40 × 4 plate with a grid of six by four holes, each a short cylinder cut in its turn from an ordinary Python loop. The solid stays closed through every cut, and the STEP carries each hole as two half-cylinders between the plate's faces.

```python
from cadaclysm_blacksmith import Frame, Profile, Solid

plate = Solid.cuboid(60, 40, 4).translate(30, 20, 2)

# Six by four holes of radius 2.5, each a short cylinder cut through the plate.
for i in range(6):
    for j in range(4):
        hole = Solid.extrude(Profile.circle(2.5), Frame.xy(), 6)
        plate = plate.cut(hole.translate(7 + 9.2 * i, 7 + 8.7 * j, -1))

plate.step("plate-holes.stp")
```

### Hollow box: Shell, then cut

A 30 mm cube shelled to 3 mm walls, which leaves a closed void inside, and a window cut through the front wall to open it. The inner faces are the outer ones offset inwards; the window's four faces run between the two.

```python
from cadaclysm_blacksmith import Solid

box = Solid.cuboid(30, 30, 30)
hollow = box.shell(3)

# A window through the front wall, to see the void the shell left.
window = Solid.cuboid(10, 8, 10).translate(0, -15, 0)
part = hollow.cut(window)
part.step("hollow-box-window.stp")
```

### Bottle: Revolve a spline

A bottle's side drawn as one degree-3 spline in the x/z half-plane, closed to the axis with three lines, and turned a full circle about Z. The side is one surface of revolution and the two caps are discs.

```python
import math
from cadaclysm_blacksmith import Profile, Solid

# The bottle's side, a degree-3 spline in the x/z half-plane (x the radius),
# closed along the axis so the ends are capped flat.
side = [(7.238, 1.498), (9.221, 3.368), (10.868, 15.965), (7.306, 22.771),
        (1.909, 24.951), (3.059, 33.424), (3.591, 33.377), (4.0, 34.0)]
knots = [0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 6, 6, 6]
profile = (Profile.path((6, 0)).nurbs_to(side, knots, 3)
           .line_to(0, 34).line_to(0, 0).line_to(6, 0).end())

bottle = Solid.revolve(profile, ((0, 0, 0), (0, 0, 1)), 2 * math.pi)
bottle.step("revolve-bottle.stp")
```

### Spline prism: Extrude a spline

A closed degree-3 spline drawn on the XY plane and pulled up 15. Three faces: the spline's wall, exact in the STEP as the surface it is, and the two flat caps.

```python
from cadaclysm_blacksmith import Frame, Profile, Solid

# A closed degree-3 spline: the control points after the start, the start last.
points = [(3.427, -2.292), (12.491, -5.040), (23.139, 3.080), (14.951, 16.721),
          (1.057, 14.037), (-0.434, 4.100), (0, 0)]
knots = [0, 0, 0, 0, 1, 2, 3, 4, 5, 5, 5, 5]
profile = Profile.path((0, 0)).nurbs_to(points, knots, 3).end()

prism = Solid.extrude(profile, Frame.xy(), 15)
prism.step("spline-prism.stp")
```

### Swept ring: Sweep along an arc

A circle of radius 2 carried once round a circle of radius 10, the profile held normal to the path all the way. A torus, in other words, but arrived at by a sweep, whose path may equally be lines and arcs joined end to end.

```python
import math
from cadaclysm_blacksmith import Profile, Solid, SweepPath

# A full turn about Z, starting on the x axis at radius 10.
path = SweepPath.at((10, 0, 0)).arc((0, 0, 0), (0, 0, 1), 2 * math.pi)

# The profile sits at the path's start, its plane normal to the path (along +Y).
start = ((10, 0, 0), (0, 0, 1), (1, 0, 0), (0, 1, 0))
ring = Solid.sweep(Profile.circle(2), start, path)
ring.step("sweep-ring.stp")
```

### Pillar on a base: Join, then fillet the joint

A round pillar raised from the top face of a 30 × 30 × 5 base and joined to it, then the circle where they meet rounded at 2. The fillet is a torus band, tangent to the base's plane on one side and to the pillar's cylinder on the other.

```python
from cadaclysm_blacksmith import Profile, Solid, Z

base = Solid.cuboid(30, 30, 5)
on_top = base.face_frame(base.faces().planar().facing(Z).one())
pillar = Solid.extrude(Profile.circle(6), on_top, 12)
part = base.join(pillar)

# The joint: the one round edge at the top of the base.
top = base.bounds[1][2]
joint = [e for e in part.edge_rows
         if not e.is_line and abs(e.segments[0][0][2] - top) < 1e-6]
part = part.fillet(joint, 2)
part.step("pillar-fillet.stp")
```

## Notebook examples

The example notebooks of https://cadaclysm.blitter.studio/notebook/, cell by cell. `show(a, b, ...)` is the notebook's own call, drawing several shapes at once; a cell ending in a solid draws it.

### A plate, a boss and a bore

Extrude, join, cut, fillet — and the colours the cuts keep.

```python
from cadaclysm_blacksmith import Frame, Profile, Solid, Z

plate = Solid.extrude(Profile.rect(120, 80), Frame.xy(), 14)
print("faces:", plate.face_count, "bounds:", plate.bounds)
plate
```

```python
top = plate.face_frame(plate.faces().facing(Z).one())
boss = (Solid.extrude(Profile.circle(22), top, 26)
        .coloured("#c8a060"))           # a brass boss: the join keeps its faces brass
part = plate.join(boss)
part
```

```python
bore = (Solid.extrude(Profile.circle(11), Frame.xy(), 60)
        .translate(0, 0, -10).coloured("#378add"))
part = part.cut(bore)                   # the hole's wall takes the tool's blue
show(part, bore.translate(150, 0, 0))   # the part, and the tool beside it
```

```python
# The plate's own corners: the vertical lines that lie between planes.
corners = part.edges().linear().parallel(Z).of(part.faces().planar())
rounded = part.fillet(corners, 12.0)
print(rounded.step_text()[:120])
rounded
```

### Outlines: paths, chains and splines

A profile drawn in pieces, closed, or through control points.

```python
from cadaclysm_blacksmith import Frame, Profile, Solid

# An outline drawn in pieces, shuffled, the sides drawn against the arc: Profile.chain
# joins them in any order and either way round, and closes the loop.
top = Profile.path((-30, 40)).arc_to(30, 40, centre=(0, 40), ccw=False).end_open()
left = Profile.path((-30, 40)).line_to(-30, 0).end_open()
base = Profile.path((-30, 0)).line_to(30, 0).end_open()
right = Profile.path((30, 0)).line_to(30, 40).end_open()
arch = Profile.chain([top, base, left, right])
tile = Solid.extrude(arch, Frame.xy(), 6)
show(arch, tile.translate(90, 0, 0))    # the outline, and the tile it extrudes to
```

```python
# An open outline closed: a hook drawn as a path ended open, and close_loop() adds the
# straight side from its end back to its start -- the open hook, the closed profile, and
# the solid that closed profile extrudes to.
hook = (Profile.path((0, 0)).line_to(40, 0).arc_to(60, 20, centre=(40, 20), ccw=True)
        .line_to(60, 40).end_open())
shut = hook.close_loop()
show(hook, shut.translate(80, 0), Solid.extrude(shut, Frame.xy(), 5).translate(160, 0, 0))
```

```python
# A hexagon, a closed spline through four control points, and a rectangle with a hole in
# it: each drawn as its outline, and beside it the solid it extrudes to.
hexagon = Profile.regular_polygon((0, 0), 30, 6)
blob = Profile.spline([(-30, -20), (30, -20), (30, 20), (-30, 20)], closed=True)
washer = Profile.rect(60, 40).with_hole(Profile.circle(12))
show(hexagon, blob.translate(0, 70), washer.translate(0, 140),
     Solid.extrude(hexagon, Frame.xy(), 8).translate(90, 0, 0),
     Solid.extrude(blob, Frame.xy(), 8).translate(90, 70, 0),
     Solid.extrude(washer, Frame.xy(), 8).translate(90, 140, 0))
```

### Press-pull, re-round, re-chamfer

Faces pushed and pulled, rounds and bevels made again.

```python
from cadaclysm_blacksmith import Frame, Profile, Solid, X, Z

# The plate of the first example in one go: a brass boss joined, a blue bore cut, the
# four upright corners rounded.
plate = Solid.extrude(Profile.rect(120, 80), Frame.xy(), 14)
top = plate.face_frame(plate.faces().facing(Z).one())
boss = Solid.extrude(Profile.circle(22), top, 26).coloured("#c8a060")
bore = Solid.extrude(Profile.circle(11), Frame.xy(), 60).translate(0, 0, -10).coloured("#378add")
part = plate.join(boss).cut(bore)
corners = part.edges().linear().parallel(Z).of(part.faces().planar())
rounded = part.fillet(corners, 12.0)
rounded
```

```python
# A face of a solid pushed out, as a face extrude does it: the plate's flat right
# side raised 20 along its normal into a tab, its top and bottom merged with the plate's.
# A negative distance pulls the face in instead.
side = rounded.faces().facing(X).one()
rounded.push_pull(side, 20)
```

```python
# A curved face pushed, as a press-pull does it: a cylinder's (or a cone's) face
# moves out along its normal, and the flat faces beside it follow -- the brass boss's wall
# pushed out 6 is a boss 12 wider, and the blue bore's pushed out 4, into the hole, a bore
# 8 narrower. Each wall's two halves move, and come back, as one.
def wall(solid, colour):
    """The face of `solid` on a cylinder, painted `colour`."""
    return next(f for f in solid.faces().cylindrical().all() if solid.face_colour(f) == colour)

fatter = rounded.push_pull(wall(rounded, boss.colour), 6)
fatter.push_pull(wall(fatter, bore.colour), 4)
```

```python
# A round made again, as a press-pull on a fillet face does it: one of the plate's
# rounded corners taken from 12 to 4 -- taken back to its sharp corner, rounded again --
# and, beside it, another taken off altogether, square again.
corners = [f for f in rounded.faces().cylindrical().all() if rounded.face_colour(f) is None]
show(rounded.refillet(corners[0], 4), rounded.unfillet(corners[1]).translate(150, 0, 0))
```

```python
# A chamfer cut again, and one taken off, as a press-pull and a delete do it on a
# chamfer's face: the part's upright corners bevelled 8 -- one bevel cut again at 3, and
# beside it another taken off, its corner square again.
uprights = part.edges().linear().parallel(Z).of(part.faces().planar())
bevelled = part.chamfer(uprights, 8)
bevels = [f for f in bevelled.faces().planar().all()
          if all(abs(n) > 0.1 for n in bevelled.face_frame(f)[9:11])]
show(bevelled.rechamfer(bevels[0], 3), bevelled.unchamfer(bevels[1]).translate(150, 0, 0))
```

### Sweeps, pipes and coils

A profile carried along a path in space, a spring.

```python
import math
from cadaclysm_blacksmith import Frame, Profile, Solid, SweepPath

# A square carried up 40 and bent to run 30 along X -- a mitred L, every wall exact --
# and a circle carried round a quarter arc: an exact surface of revolution.
bend = SweepPath.at((0, 0, 0)).line_to((0, 0, 40)).line_to((30, 0, 40))
arc = SweepPath.at((0, 0, 0)).arc(centre=(25, 0, 0), axis=(0, 1, 0), angle=math.pi / 2)
show(Solid.sweep(Profile.rect(10, 10), Frame.xy(), bend),
     Solid.sweep(Profile.circle(5), Frame.xy(), arc).translate(70, 0, 0))
```

```python
# A path drawn as a 2D chain -- a line, an arc, a Bezier fitted with tangent arcs -- laid
# on the XY plane, and a pipe run along it: a rod, and above it a tube with walls 1.5.
route = (Profile.path((0, 0)).line_to(40, 0).arc_to(60, 20, centre=(40, 20), ccw=True)
         .bezier_to((60, 50), (100, 50), (100, 80)).end_open())
path = SweepPath.along(route, Frame.xy())
show(Solid.pipe(path, 4), Solid.pipe(path, 4, thickness=1.5).translate(0, 0, 30))
```

```python
# A circle coiled about Z: a spring of four turns, climbing 12 a turn. The profile is read
# as (distance from the axis, height along it), so the circle is drawn at x = 20.
Solid.coil(Profile.circle(3).translate(20, 0), ((0, 0, 0), (0, 0, 1)), 12, 4)
```

### Revolves, lofts and drafts

A section turned about an axis, walls between sections, a taper.

```python
import math
from cadaclysm_blacksmith import Frame, Profile, Solid

# A vase: its half-section drawn as (radius, height) and turned a full circle about Z --
# and the same section turned a quarter, drawn with its axis as a sketch draws them.
section = (Profile.path((0, 0)).line_to(24, 0).line_to(28, 30)
           .arc_to(28, 60, centre=(44, 45), ccw=False)      # a waist, bowing in
           .line_to(16, 70).line_to(0, 70).line_to(0, 0).end())
show(Solid.revolve(section, ((0, 0, 0), (0, 0, 1)), math.tau),
     Solid.revolve_in_plane(section, Frame.xy(), (0, 0), (0, 1), math.pi / 2).translate(90, 0, 0))
```

```python
# A loft between two rectangles is a frustum; through three circles -- wide, narrow,
# wide -- it runs smooth: a waist, round at every height.
frustum = Solid.loft(Profile.rect(40, 40), Frame.xy(), Profile.rect(16, 16), Frame.xy((0, 0, 30)))
waist = Solid.loft_through([(Profile.circle(r), Frame.xy((0, 0, z))) for r, z in ((20, 0), (10, 25), (20, 50))])
show(frustum, waist.translate(80, 0, 0))
```

```python
# An extrusion with a draft: the walls lean out 10 degrees as they rise, each one exact --
# a plane off a line, a cone off an arc.
Solid.extrude_tapered(Profile.slot((0, 0), 40, 10), Frame.xy(), 25, math.radians(10))
```

### Shells, sheets and thickening

A hollow box, a sheet punched and thickened, open walls given thickness.

```python
from cadaclysm_blacksmith import Frame, Profile, Solid, Z

# A block shelled into an open box: walls 2 thick, its top face taken off so the hollow shows.
block = Solid.cuboid(40, 40, 30)
block.shell(2, open=block.faces().facing(Z))
```

```python
# A flat sheet -- one face, the outline's exact curves on its edges -- a hole punched
# through it by a cylinder, and the punched sheet thickened into a plate 3 thick.
sheet = Solid.face(Profile.rect(80, 50), Frame.xy())
punched = sheet.trim(Solid.cylinder(10, 20).translate(15, 0, -10), keep="outside")
show(sheet, punched.translate(0, 70, 0), punched.thicken(3).translate(0, 140, 0))
```

```python
# Open walls -- a rectangle extruded without caps -- thickened outward and inward, the
# corners on their mitres; and a tube from a circle's wall.
walls = Solid.extrude_open(Profile.rect(40, 24), Frame.xy(), 16)
show(walls, walls.thicken(2).translate(60, 0, 0), walls.thicken(-2).translate(120, 0, 0),
     Solid.extrude_open(Profile.circle(12), Frame.xy(), 30).thicken(1.5).translate(190, 0, 0))
```

### Booleans, splits and symmetry

What two solids share, a part split into bodies, mirrored and turned.

```python
import math
from cadaclysm_blacksmith import Frame, Profile, Solid

# A rod and a thinner one crossing it at right angles: what the two share, the two as one,
# and the rod with the thinner one cut through it.
rod = Solid.cylinder(20, 80).translate(0, 0, -40)
cross = Solid.cylinder(14, 80).translate(0, 0, -40).rotate(((0, 0, 0), (1, 0, 0)), math.pi / 2)
show(rod.common(cross), rod.join(cross).translate(100, 0, 0), rod.cut(cross).translate(200, 0, 0))
```

```python
# A part split by a plane into bodies -- a flat sheet splits by the whole plane it lies
# on -- each body a solid of its own, shown moved apart.
knob = Solid.sphere(25).join(Solid.cylinder(8, 50).translate(0, 0, 20))
halves = knob.split(Solid.face(Profile.rect(200, 200), Frame.xy((0, 0, 10))))
show(*[h.translate(0, 70 * i, 0) for i, h in enumerate(halves)])
```

```python
# A lug drawn on one side of the XZ plane and mirrored in it, the two joined into one
# symmetric part; then the part turned 30 degrees about Z, raised beside it.
lug = (Solid.extrude(Profile.rect(60, 30), Frame.xy(), 12).translate(0, 10, 0)
       .join(Solid.cylinder(8, 12).translate(30, 18, 0)))
whole = lug.join(lug.mirror(Frame.xz()))
show(whole, whole.rotate(((0, 0, 0), (0, 0, 1)), math.radians(30)).translate(0, 0, 30))
```

### Frames and faces

A sketch on any plane or face, a face as a sheet.

```python
import math
from cadaclysm_blacksmith import Frame, Profile, Solid, Y, Z

# A frame is where a sketch lives: Frame.at is the plane through a point square to a
# normal, and a solid's face has a frame of its own. A peg grows out of the block's front
# face along that face's normal; a plate sits on a frame leaning 20 degrees off the top.
block = Solid.extrude(Profile.rect(60, 40), Frame.xy(), 30)
front = block.faces().min(Y).one()
peg = Solid.extrude(Profile.circle(6), block.face_frame(front), 15)
lean = Frame.at((0, 0, 30), (math.sin(math.radians(20)), 0, math.cos(math.radians(20))))
show(block.join(peg), Solid.extrude(Profile.rect(24, 24), lean, 6).translate(100, 0, 0))
```

```python
# A face on its own: the block's top as a sheet -- its surface, its edges' exact curves
# -- and the prism over it, the sheet raised 10 along its normal.
top = block.faces().max(Z).one()
cap = block.face_sheet(top)
show(block, cap.translate(80, 0, 0), cap.extrude_faces(10).translate(160, 0, 0))
```

### SubD: a cage fired into a solid

A control cage pushed, pulled, creased and mirrored, then converted to exact NURBS.

```python
from cadaclysm_blacksmith import Solid, Subd

# A SubD cage: a box of 3 x 2 x 1 quads, whose smooth Catmull-Clark surface to_solid
# turns into an exact solid -- one NURBS face per patch, measured against the limit
# surface it stands for.
cage = Subd.cuboid((40, 30, 16), (3, 2, 1))
pebble, report = cage.to_solid()
print("cage faces:", len(cage.faces), "solid faces:", pebble.face_count)
print(f"patches: {report.regular} exact, {report.refined} refined, deviation {report.deviation:.1e} of the diagonal")
pebble
```

```python
# A little fighter, built on its right half: mirror_on keeps the cage symmetric in X,
# every later edit landing on both sides. Faces are picked by where their centres sit.
def where(cage, test):
    p = cage.positions
    return [i for i, f in enumerate(cage.faces) if test(*p[f].mean(axis=0))]

def scale(sx, sy, sz, dx=0, dy=0, dz=0):
    return [[sx, 0, 0, dx], [0, sy, 0, dy], [0, 0, sz, dz], [0, 0, 0, 1]]

def moved(cage, m):
    return cage.transform(cage.selection, m)

def rim(cage, faces):
    loops = cage.faces
    return [(loops[i][k], loops[i][(k + 1) % len(loops[i])]) for i in faces for k in range(len(loops[i]))]

# The hull: a box cage subdivided once -- four quads for each, the smooth surface unchanged.
ship = Subd.cuboid((16, 48, 10), (2, 2, 1)).mirror_on("x").subdivide()
# The nose: the front faces drawn out and pinched.
ship = ship.transform(("faces", where(ship, lambda x, y, z: y < -18)), scale(0.45, 1, 0.55, 0, -12, -0.5))
# The wings: the lower side faces behind the middle pulled out 24, the tips thinned and
# swept back; each tip inset, and the inner face pushed out 2 into a wingtip pod.
ship = moved(ship.extrude(where(ship, lambda x, y, z: x > 6.5 and y > 0 and z < 0), 24), scale(1, 0.6, 0.45, 0, 10, -1))
ship = moved(ship.inset(ship.selection[1], 0.3), scale(1, 1, 1, 2, 0, 0))
# Twin fins: the outer deck faces at the tail pulled up 8 and raked back, the tips'
# outline creased to a sharp edge.
ship = moved(ship.extrude(where(ship, lambda x, y, z: x > 4.5 and y > 12 and z > 3), 8), scale(0.75, 0.8, 1, 1.5, 6, 0))
ship = ship.crease(rim(ship, ship.selection[1]))
# The canopy: the deck ahead of the wings raised 2.5, a smooth bubble.
ship = ship.transform(("faces", where(ship, lambda x, y, z: x < 3 and -12 < y < 0 and z > 3)), scale(1, 1, 1, 0, 0, 2.5))
fighter, fired = ship.to_solid()
print("half cage faces:", len(ship.faces), "solid faces:", fighter.face_count, "refined patches:", fired.refined)
fighter
```

```python
# The converted fighter is an ordinary solid: a vent cut through each wing, the walls
# taking the tools' orange -- one cut, the two tools joined first.
vents = (Solid.cylinder(2.5, 20).translate(-19, 13, -10)
         .join(Solid.cylinder(2.5, 20).translate(19, 13, -10)).coloured("#ff7a2e"))
show(fighter.cut(vents), fighter.translate(80, 0, 0))
```

### A drone motor

A base, a bell with windows, a shaft and a nut; then the parts as an assembly with a joint.

```python
import math
from cadaclysm_blacksmith import Frame, Profile, Solid

# A drone motor: an orange base, a blue anodised bell with six windows, a shaft and a nut.
base = Solid.cylinder(15, 3).coloured("#ff6b0d")
bell = Solid.cylinder(15, 12).translate(0, 0, 3)
for k in range(6):
    a = k * math.pi / 3
    bell = bell.cut(Solid.cylinder(4, 10).translate(8.5 * math.cos(a), 8.5 * math.sin(a), 7))
bell = bell.coloured("#2f6fd6")
shaft = Solid.cylinder(2.5, 24).coloured("#9ea3ad")
nut = Solid.extrude(Profile.regular_polygon((0, 0), 4.6, 6), Frame.xy((0, 0, 15)), 4).coloured("#d6d8dc")

show(base, bell, shaft, nut)
```

```python
from cadaclysm_blacksmith import Assembly

# The same parts as an assembly: the bell turns on the base, a joint about Z.
motor = Assembly("motor")
motor.link("base", [motor.place(base, Frame.xy())])
motor.link("bell", [motor.place(p, Frame.xy()) for p in (bell, shaft, nut)])
motor.joint("bearing", "base", "bell")
motor.pair("bearing", "revolute", Frame.xy())
print(motor.step_text().count("REVOLUTE_PAIR"), "revolute pair")
```

```python
# A joint's value turns the mechanism: posed() returns a NEW assembly with the bell turned.
# (A joint inside a sub-assembly is named by its path.)
show(motor.pose({"bearing": 0.5}))
```

### SPARKY-01, a combat robot

A wedge hull, saw damage as cuts, a hollow shell and its mass; wheels, a spinner on a joint.

```python
import math
from cadaclysm_blacksmith import Frame, Mass, Profile, Solid, X, Y, Z

# SPARKY-01, in millimetres. The hull: a wedge side profile, extruded across the width.
W = 260.0
side = Profile.polygon([(-190, 18), (238, 18), (238, 34), (110, 112), (-190, 112)])
hull = Solid.extrude(side, Frame.at((0, W / 2, 0), (0, -1, 0), (1, 0, 0)), W)

# The top rear edge rounded, a slot through the nose for the weapon, four wheel wells.
rear = hull.edges().linear().parallel(Y).min(X).max(Z)
hull = hull.fillet(rear, 14.0)
hull = hull.cut(Solid.cuboid(190, 44, 260).translate(160, 0, 100))
# Every strip the wells leave -- behind the rear pair, above all four -- stays thicker
# than the two 6 mm walls the shell below gives it, or the hollow hull would cross itself.
for x in (-105, 105):
    for side_y in (-1, 1):
        hull = hull.cut(Solid.cuboid(132, 50, 100).translate(x, side_y * (W / 2 - 18), 40))
hull = hull.coloured("#ff7a2e")
hull
```

```python
# Battle damage: a horizontal spinner bit the flank twice. Each bite is a plain cut,
# a thin tilted disc overlapping the side -- the hole is real geometry. Both land on the
# full-height flank between the wheel wells, clear of them, the floor and the deck.
hurt = hull
for z, tilt in ((45, 0.12), (82, -0.10)):
    blade = Solid.cylinder(26, 10).rotate(((0, 0, 0), (1, 0, 0)), tilt)
    hurt = hurt.cut(blade.translate(0, W / 2 + 26 - 16, z - 5))

# Hollowed to 6 mm walls; the mass comes from the geometry (aluminium, kg per mm^3),
# measured to 0.1 % -- plenty for kilograms, and far quicker than the default.
ALU, STEEL, RUBBER = 2.7e-6, 7.85e-6, 1.2e-6
def kg(solid, density):
    return Mass.of(solid, 1e-3).mass(density)

shell = hurt.shell(6.0)
print(f"hull: solid {kg(hurt, ALU):.2f} kg, hollow {kg(shell, ALU):.2f} kg")
shell
```

```python
# Many holes at once: join the tools, then cut once -- one boolean instead of one per hole.
def cut_all(solid, tools):
    tools = list(tools)
    for t in tools[1:]:
        tools[0] = tools[0].join(t)
    return solid.cut(tools[0])

def around(n, r, z, tool, turn=0.0):
    """n copies of tool, on a circle of radius r at height z, each turned to face out."""
    for k in range(n):
        a = 2 * math.pi * k / n + turn
        yield tool.rotate(((0, 0, 0), (0, 0, 1)), a).translate(r * math.cos(a), r * math.sin(a), z)

# The running gear: one wheel -- a tyre with tread grooves, a recessed hub -- placed four times.
tyre = cut_all(Solid.cylinder(52, 36), [*around(14, 52, 18, Solid.cuboid(10, 6, 60)),
                                        Solid.cylinder(30, 10).translate(0, 0, 30)])
tyre = tyre.coloured("#1c1c1e")
hub = cut_all(Solid.cylinder(30, 6).translate(0, 0, 30),
              [Solid.cylinder(9, 20).translate(0, 0, 25), *around(5, 19, 25, Solid.cylinder(5, 20))])
hub = hub.coloured("#9aa0a6")
wheels = []                             # tyre, hub, tyre, hub, ...
for x in (-105, 105):
    for side_y in (-1, 1):
        out = ((0, 0, 0), (1, 0, 0)), -side_y * math.pi / 2    # the wheel's +Z turned to face out
        wheels += [p.rotate(*out).translate(x, side_y * W / 2, 52) for p in (tyre, hub)]

# The weapon: a three-tooth disc with lightening holes, on its axle in the nose slot.
disc = Solid.extrude(Profile.star((0, 0), 86, 58, 3).round(6.0), Frame.xy((0, 0, -11)), 22)
disc = cut_all(disc, [Solid.cylinder(12, 40).translate(0, 0, -20),
                      *around(3, 40, -20, Solid.cylinder(13, 40), turn=0.5)])
upright = ((0, 0, 0), (1, 0, 0)), -math.pi / 2                  # Z onto Y
disc = disc.rotate(*upright).translate(165, 0, 84).coloured("#cfd4da")
axle = Solid.cylinder(11, 120).rotate(*upright).translate(165, -60, 84).coloured("#6b7178")

# A bolted top plate, and the brain's sensor bar: two lenses and an antenna.
spots = [(px, py) for px in (-170, -60, 50) for py in (-100, 100)]
plate = cut_all(Solid.cuboid(250, 236, 6).translate(-60, 0, 116),
                [Solid.cylinder(6, 20).translate(px, py, 105) for px, py in spots])
plate = plate.coloured("#3e444c")
bolts = [Solid.cylinder(4.5, 9).translate(px, py, 113).coloured("#b8bec6") for px, py in spots]
head = Solid.cuboid(40, 110, 34).translate(-150, 0, 136)
forward = ((0, 0, 0), (0, 1, 0)), math.pi / 2                  # Z onto X
lenses = []
for py in (-28, 28):
    head = head.cut(Solid.cylinder(13, 10).rotate(*forward).translate(-133, py, 138))
    lenses.append(Solid.cylinder(11, 10).rotate(*forward).translate(-132, py, 138).coloured("#38d9ea"))
head = head.coloured("#2b3036")
antenna = Solid.cylinder(2.5, 90).translate(-160, 40, 153).join(Solid.sphere(6).translate(-160, 40, 245))
antenna = antenna.coloured("#ff3b30")

body = [shell, plate, head, antenna, *bolts, *lenses]
show(*body, *wheels, disc, axle)
```

```python
from cadaclysm_blacksmith import Assembly

# The robot as an assembly: the body, four wheels and the weapon, each a link; the
# spinner on a revolute joint about its axle (the pair frame's z, along Y).
robot = Assembly("sparky-01")
robot.link("body", [robot.place(p, Frame.xy()) for p in body])
robot.link("weapon", [robot.place(p, Frame.xy()) for p in (disc, axle)])
robot.joint("spinner", "body", "weapon")
robot.pair("spinner", "revolute", Frame.at((165, 0, 84), (0, 1, 0)))
for i in range(4):
    robot.link(f"wheel {i + 1}", [robot.place(p, Frame.xy()) for p in wheels[2 * i:2 * i + 2]])

# Its mass, material by material, straight from the geometry.
total = (sum(kg(p, ALU) for p in [shell, head, antenna, *lenses, *wheels[1::2]])
         + sum(kg(p, STEEL) for p in [plate, disc, axle, *bolts])
         + sum(kg(p, RUBBER) for p in wheels[0::2]))
print(f"SPARKY-01: {total:.2f} kg")

# A joint's value turns the weapon: posed() returns a new assembly, the disc spun 50 degrees.
show(robot.pose({"spinner": math.radians(50)}))
```

### Machining a plate

A part, a job that works out its own toolpaths, and the stock cut on the timeline.

```python
from cadaclysm_blacksmith import Frame, Job, Profile, Solid, Stock, Tool

# An 80 x 50 x 12 plate: rounded corners, a pocket round a boss, four through holes.
part = Solid.extrude(Profile.rect(80, 50).round(6), Frame.xy(), 12)
pocket = Profile.rect(40, 24).round(4).with_hole(Profile.circle(5))
part = part.cut(Solid.extrude(pocket, Frame.xy((0, 0, 7)), 5))
for x in (-32, 32):
    for y in (-17, 17):
        part = part.cut(Solid.cylinder(3, 12).translate(x, y, 0))
part
```

```python
# A job on a block 3 mm bigger all round: machine() works out the facing, the pockets
# and the drilling, and reports anything it could not cut.
end_mill = Tool.flat(1, 6, 20, 800, 200, 12000)
drill = Tool.drill(2, 6, 30, 150, 3000)
job = Job(Stock.around(part, 3), safe_z=25, name="plate")
print(job.machine(part, end_mill, drills=[drill]))
print([p.name for p in job.gcode()])
```

```python
# Play it under the view; Deviation in the colour menu shows how close each cell is to the part.
show(job, part=part)
```

## API reference (Python)

Every class and call a part needs, as the wrapper declares it. `Solid.name(...)` is called on the class, `solid.name(...)` on an instance; the other classes likewise. Frames and axes: pass a `Frame`, twelve numbers or four `(x, y, z)` triples for a frame, and six numbers or two triples for an axis.

### Module functions

The kernel's own module: its version, licence, STEP and `.brep` writers. The kernel and the reader are one library, so its licence call and the reader's set the same licence.

```python
evaluate_part(text: str, configuration: 'str | None' = None, params: 'str | Mapping[str, object] | None' = None, read: 'Sequence[str] | None' = None) -> PartEvaluation
```
A part document evaluated as a whole part in one call, with no `Document` to manage: `text` is the saved document (its linked sub-parts embedded), `configuration` picks one of its configurations (none: its active one), `params` lays values over its own — a JSON object as a `component.instance`'s `params` takes it: numbers, lists and expressions such as `"=w * 2"`, so a text is quoted, `"='white'"` — and `read` names params to read back. The part is evaluated as a host document's instance of it would be, so its configuration, suppression, `part.include`s, connectors and joints come out as any host sees them. Answers a `PartEvaluation`: the bodies with their solids, and the rest as JSON. An unknown configuration or param, and a part that does not evaluate, raises `BuildError` (`part_evaluate: ...`).

```python
write_step(path: FilePath, solids: Sequence[Solid], schema: Schema = None, unit: Unit = 'mm') -> None
```
Write several solids as one STEP file, each its own body. `unit` is `mm`, `m` or `in`. `schema` is left out for AP203 (built in — no file needed; AP242 when any solid, face or edge is coloured, since AP203 has no colour entities), the name of another built-in schema such as AP242's `AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF` (AP214's `AUTOMOTIVE_DESIGN` cannot carry the writer's `mechanical_context`), or a custom EXPRESS schema: a path to its `.exp` or its text. Colours from `coloured` and `edges_coloured` are written as STEP styling wherever the schema has it, a solid's read back as the node's colour; a named schema without it writes the solids bare.

```python
write_step_assembly(path: FilePath, parts: Mapping[str, Solid], placements: Iterable[tuple[str, FrameLike]], schema: Schema = None, unit: Unit = 'mm') -> None
```
Write an assembly as one STEP file: `parts` names each solid, in its own coordinates, and each is written once as its own product; `placements` lists `(name, frame)` pairs, each an occurrence of that part at that frame (right-handed and orthonormal), all under one root product. A reader tessellates a part once however many times it is placed, and shows each placement under its part's name. `schema` and `unit` as `write_step`.

```python
write_brep(path: FilePath, solids: Sequence[Solid]) -> None
```
Write several solids as one OCCT `.brep` file, each its own solid under one compound (a single solid is the file's root): the exact surfaces and curves, with a curve in each face's own parameters for every edge, so Open CASCADE's `BRepTools::Read` gives a shape its `BRepCheck_Analyzer` finds valid. No unit is declared — a `.brep` carries none — so the numbers written are the numbers held. The library writes the file itself.

```python
write_sat(path: FilePath, solids: Sequence[Solid], unit: Unit = 'mm') -> None
```
Write several solids as one ACIS SAT file, each its own body: planes, cylinders, cones, spheres and tori as their own records, splines and swept surfaces as exact NURBS, in the layout Rhino's own exporter writes. `unit` is `mm`, `m` or `in` and goes into the header as millimetres per unit. A path ending `.sab` is written as binary ACIS instead, the same records tagged; every reader here opens either. The library writes the file itself, so a refusal names it.

```python
write_3dm(path: FilePath, solids: Sequence[Solid], unit: Unit = 'mm') -> None
```
Write several solids as one Rhino `.3dm` (version 8, which Rhino 8 and 9 open), one object each: its exact brep — the surfaces and trims as they are — or, where a body has no exact form there, its mesh, with a warning saying so. Each object is named as its solid is and coloured with the solid's own colour, each painted face with its own (Rhino keeps it on the face; a body written as its mesh carries them as vertex colours; an edge's own colour has no place in a `.3dm` and is left out, with a warning saying so), and carries the solid's attributes as user text. `unit` is `mm`, `m` or `in` and is the file's unit: the numbers written are the numbers held. The library writes the file itself, so a refusal names it.

```python
mesh_file(solids: Sequence[Solid], format: str = 'stl', names: 'Sequence[str] | None' = None, looks: 'Sequence[Sequence[float]] | None' = None, tolerance: 'float | None' = None) -> bytes
```
Several solids meshed at `tolerance` — each the mesh `Solid.mesh()` hands out — as one file's bytes in `format`: `"stl"` (binary, every solid in one body), `"stl-ascii"` (one body named as the first solid), `"obj"` (one named object a solid, no material library), `"glb"` or `"gltf"` (one named node a solid in a material of its own; the `.gltf` with its buffer embedded), `"3mf"` (a 3MF package, one named object a solid, in millimetres), `"ply"` (binary little-endian) or `"ply-ascii"` (PLY, every solid's triangles in one body). 3MF and PLY carry the solids' colours — each face its own where it was painted, else the solid's; 3MF a colour a triangle, PLY a colour a vertex — and none when no solid is coloured. `names` one a solid (left out: each solid's own name, else `Solid 1`, `Solid 2`, ...); `looks` one a solid, six numbers each — linear `r, g, b, a, metallic, roughness` in 0..1 — the glTF's materials (left out: each solid's own colour); the other formats ignore them. No solids, an unknown format, or names or looks not one a solid raises `BuildError`.

```python
svg(things: Sequence[Solid | Profile], path: FilePath | None = None) -> str | None
```
Several solids and profiles' wireframe as one SVG, any mix and any order: a `<g id="solid-<i>">` per solid then a `<g id="profile-<i>">` per profile, each stroked in its own colour where it carries one — a solid's edge colour first, then its body colour (a face colour says nothing about a wireframe) — and the keywords' `stroke=` otherwise. The keywords are `Scene.svg`'s own: `view=` (front, back, left, right, top, bottom, iso), `az=`/`el=` over it, `up=` (default `z`: neither a solid nor a profile carries a convention of its own to default it from), `fov=` (0, the default, is orthographic), `size=`, `margin=`, `tolerance=`, `stroke=` and `background=` (`"#rgb"`, `"#rrggbb"` or a CSS colour name in every language, beside that language's own numeric form; `background=` `None` for transparent), `width=` (the stroke's, in page units), `edges=`, `curves=`, `isocurves=`, `polylines=` (which line sets are drawn; edges by default), and `silhouettes=` (also draw where each solid's surfaces turn away from the eye — the outline a sphere has no edge for, on by default: a sphere's and a torus's only curves are the seams where their one face meets itself, which are not edges of the body and are never drawn, so without it those two draw a blank page. A line set in its own right, so `silhouettes=` with `edges=` off draws the outline alone).

`hidden=` draws the solids through hidden-line removal, the solids on the page hiding one another, seen from the eye the other words describe: `None` (the default) draws every line, `"removed"` only what is seen — edges in `solid-<i>`, outlines in `solid-<i>-silhouettes` — and `"dashed"` adds the hidden lines, dashed, in a `solid-<i>-hidden` group. Profiles neither hide nor are hidden.

A list of solids alone draws exactly as it always did. The SVG is the drawing itself: with `path`, writes it to the file and returns `None`; without, returns the SVG text. Both lists empty raises `BuildError`; so does anything in them that is neither a solid nor a profile, a refused option, or a failed write.

```python
hlr(solids: 'Sequence[Solid]', *, direction=None, up=(0.0, 0.0, 1.0), eye=None, target=(0.0, 0.0, 0.0), tolerance=None, iso=0, smooth_angle=None) -> Hlr
```
Hidden-line removal of several solids, each where it stands, every solid hiding the others: what a drawing of them shows, and what it shows only dashed, as an `Hlr`. A parallel view along `direction` (from the eye toward the model; default `(0, 1, 0)`, the front) with `up` the page's up (default `(0, 0, 1)`), or, with `eye`, a perspective from `eye` toward `target` — not both `direction` and `eye`. Each line is a span of an edge's own curve or of a silhouette, exact as rational cubic Béziers; `iso` above 0 adds that many isocurves each way on every face; `smooth_angle` (radians, default one degree) is how near tangent two faces are for the edge between them to be `"smooth"`. `tolerance` `None` or 0 is the solids' effective tolerance. View coordinates are the camera's, x right and y up, the origin on the sight line through the solids' box centre. No solids, a zero `direction` or `up`, `up` along the sight line, `eye` on `target`, or an angle or tolerance out of range raises `BuildError`.

```python
hlr_mesh(meshes: 'Sequence[TriangleMesh]', *, direction=None, up=(0.0, 0.0, 1.0), eye=None, target=(0.0, 0.0, 0.0), tolerance=None, feature_angle=None) -> Hlr
```
`hlr` of triangle meshes (`TriangleMesh`), each a solid of flat triangles: its lines are the edges whose two triangles turn by more than `feature_angle` (radians, default thirty degrees), the edges with one triangle, and the edges between a triangle facing the eye and one facing away (the outlines); the triangles hide exactly. Each line's source is a mesh edge, its two vertices. The same view words as `hlr`, bar `iso` and `smooth_angle`.

```python
projected_outline(solids: 'Sequence[Solid]', *, direction=None, up=(0.0, 0.0, 1.0), eye=None, target=(0.0, 0.0, 0.0), tolerance=None) -> list[Profile]
```
The boundary of the union of the solids' projections, as closed `Profile`s in `hlr`'s view coordinates: each outer loop counter-clockwise with its holes clockwise inside it, so a through hole seen along its axis is a hole. The silhouette a part casts — what a laser cuts or a pocket clears — ready to extrude. `hlr`'s view words, bar `iso` and `smooth_angle`.

```python
spun_profile(solids: 'Sequence[Solid]', axis, toward: 'Point3', tolerance: 'float | None' = None) -> SpunProfile
```
The spun profile of `solids` about `axis`, as Fusion's: the region every point of the bodies sweeps when spun about the axis, cut by the half plane through the axis toward `toward`, as closed `Profile`s — x the distance from the axis, y the height along it from the axis point; outer loops counter-clockwise, holes clockwise. A turned part's outline, ready to revolve again. Planes, cylinders, cones, spheres and tori and line and circle edges give exact lines, arcs and hyperbolas; free-form folds are traced and fitted within `tolerance` (`None`: a millionth of the outline's size). Answers a `SpunProfile`. No solids, an axis with no direction or a `toward` along the axis raises `BuildError`.

```python
pages_pdf(pages: 'Sequence[Page]', path: 'FilePath | None' = None) -> bytes
```
Several `Page`s as one PDF, a page each in order; each title block's sheet field reads `1 / n`, `2 / n`, ... unless its own fields set it. No pages raises `BuildError`.

```python
dxf_profiles(text: str, tolerance: 'float | None' = None) -> list[Profile]
```
A DXF file's closed loops as `Profile`s, the way back from a drawing: its lines, arcs, circles, ellipses, polylines and splines (blocks inserted) chained end to end within `tolerance` (`None` or 0: the effective tolerance over the drawing's extents) into closed loops, each hole nested in the loop around it. Text that is not DXF raises `BuildError`, naming the line it stopped at.

```python
svg_profiles(text: str, tolerance: 'float | None' = None) -> list[Profile]
```
An SVG file's closed shapes as `Profile`s: its paths (lines, cubic and quadratic Béziers and elliptical arcs, absolute and relative), rectangles (rounded too), circles, ellipses and polygons, each with its groups' transforms, every curve exact (an arc as rational quadratic pieces), in the file's user units with y flipped so the drawing reads upright — chained and nested as `dxf_profiles` does. `tolerance` `None` or 0: the effective tolerance over the drawing's extents. Text with no `<svg>`, or a path or transform that cannot be read, raises `BuildError`.

```python
HLR_KINDS = ('sharp', 'smooth', 'outline', 'iso', 'boundary')
```
The kinds of a hidden-line view's lines, in the C API's numbering from 0: `"sharp"` (an edge between faces that meet at an angle), `"smooth"` (an edge between faces near tangent), `"outline"` (a silhouette, where a surface turns away from the eye), `"iso"` (an isocurve) and `"boundary"` (an edge with one face, a sheet's rim).

```python
SQUISH_DEFORMATIONS = {'free': 0, 'stretch_mostly': 1, 'stretch_only': 2, 'compress_mostly': 3, 'compress_only': 4}
```
The deformations `Solid.squish()` takes, by name, and their C API codes: `free` 0, `stretch_mostly` 1, `stretch_only` 2, `compress_mostly` 3 and `compress_only` 4.

```python
EXPLODE_KINDS = ('translate', 'rotate', 'radial')
```
The step kinds `Assembly.explode_step()` takes, by name, and their C API codes: `translate` 0, `rotate` 1 and `radial` 2.

```python
BEND_KINDS = ('allowance', 'deduction', 'k_factor')
```
What a `BendTable`'s values and a bend override are, by name, and their C API codes: `allowance` 0, `deduction` 1 and `k_factor` 2.

```python
FORM_KINDS = ('louvre', 'dimple', 'emboss', 'lance', 'rib', 'gusset', 'punch')
```
The formed features' kinds, by name, and their C API codes: the tools `Solid.sheet_form()` takes, `louvre` 0, `dimple` 1, `emboss` 2, `lance` 3 and `rib` 4; then `gusset` 5 (`Solid.sheet_gusset()`) and `punch` 6 (`Solid.sheet_punch()`), which a `FlatForm` reads back but `sheet_form` refuses.

```python
PAGE_UNITS = {'unitless': 0, 'in': 1, 'ft': 2, 'mm': 4, 'cm': 5, 'm': 6}
```
The units a `Page` can be drawn in, by name, and the DXF `$INSUNITS` code each is written as: `unitless` 0, `in` 1, `ft` 2, `mm` 4, `cm` 5 and `m` 6.

```python
version() -> str
```
The version of the kernel library actually loaded.

```python
flavour() -> str
```
Which library the kernel loaded: `"full"` or `"kernel"` for a flavour of the single `cadaclysm` library, and `"kernel"` for the separate `cadaclysm_blacksmith` of earlier releases. Loading the kernel from the reader flavour raises `BuildError` at once, naming the flavours that have a kernel; a call the loaded flavour does not have (a writer or a part on `"kernel"`) raises `BuildError` when it is made.

```python
features() -> str
```
The features the kernel's library was built with, comma-separated, as the reader's query answers them; empty for the separate `cadaclysm_blacksmith`.

```python
build() -> dict[str, str]
```
The loaded kernel's build: its version, the commit and branch it was built from (`"unknown"` built from no checkout), when (a release's pinned date), and its build date — `{"branch": "master", "commit": "7e4b5058e", "date": "2026-11-14", "time": "2026-11-14T10:22:31Z", "version": "0.14.2"}`. What an app shows as the cadaclysm it runs on. Python returns it as a dict and JavaScript as an object; the other languages return the JSON text.

```python
pair_freedom_count(kind: str) -> int
```
How many freedoms a pair kind has, so a caller can size `Assembly.pair()`'s `ranges`. 0 for an unknown name, and for `fully_constrained`, which has none.

```python
set_option(name: str, value: float) -> None
```
Set a kernel option, by its name, for the whole process from the next call on — every thread, every solid. The options are numbers under stable names, one call for all of them, so an option added later needs no new function:

`boolean.mesh_budget` (default 500000): the most triangles a boolean (join, cut, common, split) builds its trees from, its two solids' meshes together. Past it the boolean refuses with a tolerance error rather than running for minutes or hours. A whole number, at least 1, or infinity for no limit.

`boolean.finest_tolerance` (default 1e-8): the finest tolerance a boolean takes, as a share of how far its two solids reach; under it the boolean refuses before meshing anything. From 0 (no floor) to below 1.

`profile_boolean.point_budget` (default 8000000): the most points a profile boolean follows its two profiles' arcs and splines with. Past it the boolean refuses with a tolerance error; 8 million is about 128 MB. A whole number, at least 1, or infinity for no limit.

`measure.default_accuracy` (default 1e-7): the relative accuracy `Solid.mass()`, `Solid.edge_length()`, `Profile.length()` and the arc-length samples (`Solid.edge_point_at_length()`, `Profile.point_at_length()` and their divides) refine to when they are asked for 0, the default. Above 0 and below 1. `Solid.oriented_box()` has its own default, 1e-5, and does not read it.

`step.validation_properties` (default 0): whether a STEP part file (`Solid.step()`, `write_step`) carries each body's geometric validation properties — the surface area, the volume and the centroid this kernel measures for it, stated in the file so the kernel that reads it can check the transfer against its own measurement of the same geometry. 1 to write them, 0 not to. Off by default because it measures every body in the file at `step.validation_accuracy`. With no schema named the file moves to AP242, as a colour moves it, since AP203's first edition has no entity to state a property with; a named schema that cannot state them raises `BuildError` rather than writing the file without the figures. A body whose measurement is refused is written without properties, and the file is still written. An assembly file (`write_step_assembly`) never carries them. A reader finds them again on the node, under `Node.attributes`.

`step.validation_accuracy` (default 1e-5): the relative accuracy each body is measured to for those figures — 1e-5, as `Solid.oriented_box()`'s own default, not `measure.default_accuracy`'s 1e-7, because 1e-7 costs tens of seconds on a free-form body and a file is a whole model of them. Above 0 and below 1. STEP has no field for an error bound, so the figures written are as good as this and no better: a receiver who wants to compare against a finer figure asks for a finer one here.

`tolerance.relative` (default 1e-4): the share of a solid's size a verb given no tolerance (0, or none where the language has it) works at, unless the solids declare a looser absolute tolerance — see `effective_tolerance`. Above 0 and below 1.

`tolerance.angular` (default one degree, in radians): the angle that stands in where nothing declares one. Above 0 and below a right angle.

`intersect.free_form_exact` (default 0): whether `Solid.intersect()`'s exact route takes free-form faces too — NURBS, extrusion, revolution and sum faces, each held as its exact NURBS — rather than only planes, cylinders, cones, spheres, tori and certified helical walls. Where it answers, every chain lies on its exact curve, certified to have missed no branch. 1 to take them, 0 not to. Off by default because an exact answer on a free-form body costs several times the mesh route's (a median 3.9 s against 0.7 s on corpus bodies against their turned copies), and where the exact route refuses — a near-tangent pair it cannot certify, a face with no exact NURBS form — the mesh route still runs after it. There is no work budget. The booleans read `boolean.free_form_exact` instead, and the section verbs never read it.

`boolean.free_form_exact` (default 0): whether the booleans' exact route takes free-form faces too, as `intersect.free_form_exact` does for `Solid.intersect()`: NURBS, extrusion, revolution and sum faces, each held as its exact NURBS, in `Solid.join()`, `Solid.cut()`, `Solid.common()`, `Solid.split_sheet()` and the verbs built on them. 1 to take them, 0 not to. Where the exact route cannot certify a step — a pair, a ray or a measurement on a free-form face, a face with no exact NURBS form — it refuses and the mesh route answers, as with the option off. Off by default: on a free-form body the attempt costs time the mesh route does not, and there is no work budget. `Solid.intersect()` never reads it.

A name that is not an option, or a value the option does not take, raises `BuildError` and changes nothing, saying which and what it takes.

```python
option(name: str) -> float
```
A kernel option's value, by its name: what `set_option` last set, else its default (see `set_option` for the names). A name that is not an option raises `BuildError`, listing the ones there are.

```python
set_thread_count(count: 'int | None' = None) -> None
```
Set how many threads the kernel may work on, for the whole process: 0 for every core the machine offers (the default), 1 to keep every call on the calling thread (no thread is started), `n` for at most `n` at once. Every parallel loop of the kernel reads it — the STEP and IFC readers, a document's realize, booleans, meshing, measurement and implicit solids. Safe at any time from any thread: a call already running keeps the count it started with. The answers are the same on any count. The web build has no threads: it accepts the call and works on one.

```python
thread_count() -> int
```
How many threads the kernel may work on now: the count `set_thread_count` set, or every core the machine offers where it is 0. Always 1 in the web build.

```python
thread_sizes() -> list[ThreadSize]
```
The whole thread size table as `ThreadSize`s: ISO metric coarse M1 .. M64, ISO metric fine M8x1 .. M64x4, UNC #1 .. 1-1/2", UNF #0 .. 1-1/2", in that order, each by ascending major.

```python
thread_size(designation: str) -> ThreadSize
```
The `ThreadSize` `designation` names: the exact designation first, then forgiven — case and spaces ignored, `"M10"` the coarse row, `"M10x1.25"` the fine one, `"1/4-20"` the UNC or UNF row of that TPI. A designation no row matches raises `BuildError`.

```python
contiguous_edges(solids: 'Iterable[Solid]', tolerance: 'float | None' = None) -> list[ContiguousPair]
```
Edges that coincide across faces that are not sewn (OCCT's `BRepOffsetAPI_FindContigousEdges`): the free edges of `solids` — bordered by one face — that run along one another within `tolerance`, one `ContiguousPair` each, whole pairs first, then those that only partly overlap. Nothing is changed: the report says what sewing would join. No solids raises `BuildError`.

```python
ray_shoot(solids: 'Iterable[Solid]', origin: Point3, direction: Point3, max_reflections: int = 10, tolerance: 'float | None' = None) -> list[RayBounce]
```
A ray shot from `origin` along `direction` through `solids`, reflected off each face it strikes about the face's outward normal (Rhino's `Intersection.RayShoot`): the strikes in order, one `RayBounce` each, at most `max_reflections` (10 by default), ending early where the ray leaves every body. `tolerance` `None` is the bodies' effective tolerance. No solids, a direction with no length or `max_reflections` 0 raises `BuildError`.

```python
project_points_to_solids(solids: 'Iterable[Solid]', points: 'Iterable[Point3]', direction: Point3, tolerance: 'float | None' = None) -> list[ProjectedPoint]
```
Points projected onto bodies along `direction` (Rhino's `Intersection.ProjectPointsToBreps`): where the whole line through each of `points` along `direction` — ahead of the point and behind it — meets the faces of `solids`, one `ProjectedPoint` each, by point then by `t`. A point on a face is one hit at `t` 0. `tolerance` `None` is the bodies' effective tolerance. No solids or a direction with no length raises `BuildError`.

```python
project_points_to_meshes(meshes: 'Iterable[TriangleMesh]', points: 'Iterable[Point3]', direction: Point3) -> list[ProjectedPoint]
```
Points projected onto triangle meshes along `direction` (Rhino's `Intersection.ProjectPointsToMeshes`): where the whole line through each of `points` along `direction` passes through the triangles of `meshes`, one `ProjectedPoint` each (`target` the mesh, `element` the triangle), by point then by `t`. No meshes or a direction with no length raises `BuildError`.

```python
wrap(solids: 'Iterable[Solid]', offset: float = 0.0, tolerance: 'float | None' = None, planes: 'Iterable[tuple[Point3, Point3]] | None' = None) -> Solid
```
The convex solid around `solids` (NX's wrap geometry), its faces pushed `offset` out: planar faces only, a box round a box. Curved geometry is followed by its mesh within `tolerance` — every face stands between `offset` and `offset` plus `tolerance` off the bodies' convex hull, exactly at `offset` for planar bodies — and `tolerance` `None` is the bodies' effective tolerance. Each of `planes` (at most 8, each an origin and a normal) splits the bodies first, each side wrapped on its own and the wraps joined, which follows an L or a bent part more closely. No solids, a negative `offset`, a plane with no normal or bodies that span no volume raises `BuildError`.

```python
mesh_clash(meshes: 'Iterable[TriangleMesh]', others: 'Iterable[TriangleMesh] | None' = None, clearance: float = 0.0, tolerance: 'float | None' = None, allowed: 'Iterable[tuple[int, int]]' = ()) -> list[MeshClash]
```
Which triangle meshes interfere or come within `clearance` (Rhino's `MeshClash` and `MeshInterference`): `meshes` against one another, or against `others` where given, pairs in `allowed` (designed contacts, index pairs) skipped, one `MeshClash` a clashing pair. A pair penetrates where an edge of one passes through a triangle of the other by more than `tolerance` either side, or one closed mesh holds the other; else it touches where the gap is within `tolerance`, or is too close within `clearance`; farther pairs are not reported. `tolerance` `None` is rounding (1e-9 of the pair's extent). An empty set, a negative `clearance` or an `allowed` pair out of range raises `BuildError`.

```python
hole_series(bodies: 'Iterable[Solid]', point: 'Point3', direction: 'Point3', start_diameter: float, middle_diameter: float, end_diameter: float, *, head=None, head_diameter=0.0, head_depth=0.0, head_angle=math.radians(90), end_depth=None, tip_angle=math.radians(118), tolerance=None, thread=None, thread_depth=None, thread_modelled=True, left_handed=False) -> HoleSeriesResult | TappedSeriesResult
```
`bodies` drilled along one axis by one hole series (SOLIDWORKS' hole series), as a `HoleSeriesResult`: the axis from `point` along `direction`; the bodies it enters, nearest first, are the series — the first (the start) drilled through with `start_diameter` and the head (`None`, `"counterbore"` `head_diameter` by `head_depth`, `"countersink"` `head_diameter` at `head_angle`, from its entry), each middle one through with `middle_diameter`, the last (the end) with `end_diameter`, through, or blind `end_depth` deep from its entry with a drill point of `tip_angle`. Bodies the axis misses come back as they were. Another `head`, a zero direction, a diameter not positive, fewer than two bodies on the axis, or a body's own hole refusals raises `BuildError`.

```python
hole_series(bodies: 'Iterable[Solid]', point: 'Point3', direction: 'Point3', start_diameter: float, middle_diameter: float, end_diameter: float, *, head=None, head_diameter=0.0, head_depth=0.0, head_angle=math.radians(90), end_depth=None, tip_angle=math.radians(118), tolerance=None, thread=None, thread_depth=None, thread_modelled=True, left_handed=False) -> HoleSeriesResult | TappedSeriesResult
```
`hole_series` with a tapped end, as a `TappedSeriesResult`: the end body's hole tapped with the thread table's `thread` as `Solid.hole()` taps one — an `end_diameter` of 0 the tap drill, the thread from the end body's entry for `thread_depth` (`None`: the bore's length), modelled or (`thread_modelled` false) a bore and a cosmetic thread record, `left_handed` as asked. An unknown size, a tapered pipe thread, or `hole_series`' refusals raises `BuildError`.

Python spells it `hole_series(..., thread=..., thread_depth=None, thread_modelled=True, left_handed=False)`.

```python
section_names() -> list[str]
```
The section table's designations, in table order: square and rectangular hollow sections (`SHS`, `RHS`, EN 10219), round tube (`CHS`), equal angles (`L`, EN 10056), parallel-flange channels (`UPE`) and I-beams (`IPE`), each by ascending size — what `Profile.section()` draws.

```python
section(designation: str) -> Section
```
The table's section `designation` (case and spaces ignored: `"shs 40x40x3"`) as a `Section`: its kind and dimensions. A designation the table does not hold raises `BuildError`.

```python
cut_list(solids: 'Iterable[Solid]', tags: 'Iterable[str] | None' = None, tolerance: 'float | None' = None) -> CutList
```
A weldment's cut list: `solids` grouped where they are the same body up to a rigid motion (as `Solid.coincidence_transform()` decides; a mirror image is another body), as a `CutList`. Each group gives its bodies, its tag (the first body's of `tags`, one per solid or none), its stock length along the body's axis (the direction of its straight edges), its end cut angles and one body's volume. No solids, or a tag count not the solids', raises `BuildError`.

```python
infer_joints(a: 'Solid', b: 'Solid', frame_a: 'FrameLike | None' = None, frame_b: 'FrameLike | None' = None, pick_a=None, pick_b=None, tolerance: 'float | None' = None) -> list[JointCandidate]
```
The joints solids `a` and `b` suggest, best first, as `JointCandidate`s — Fusion's inferred and as-built joints. Each solid is placed by its frame (none: where it is), so two parts can be asked where an assembly holds them. Coaxial cylinders or circular edges whose radii fit (within 10% of the smaller) give `revolute` and `cylindrical` — revolute first, 0.95 to 0.7, where a facing shoulder stops the slide, else cylindrical 0.9, revolute 0.8; a cylinder between two parallel walls of the other body `2r` apart gives `pin_slot` 0.9, x along the slot; two spheres on one centre `spherical` 0.95; two coplanar faces facing each other `planar` 0.6. `pick_a` / `pick_b` keep only the candidates resting on one face, or one edge (an edge-table index), of that body. Apply one with `Assembly.pair_candidate()`. Nothing that fits is an empty list; a pick past the last face or edge, or a frame that is not rigid, raises `BuildError`.

```python
nest(profiles: 'Iterable[Profile]', sheet: 'Point2', quantities: 'Iterable[int] | None' = None, priorities: 'Iterable[int] | None' = None, max_sheets: int = 0, spacing: float = 0.0, margin: float = 0.0, rotations: int = 4, resolution: 'float | None' = None, tolerance: 'float | None' = None) -> Nest
```
2D true-shape nesting — Fusion's arrange, 2D: closed `profiles` (holes kept, so small parts drop into them) packed onto sheets `sheet_width` by `sheet_height`, as a `Nest`. `quantities` copies of each (none: one), higher `priorities` placed first, then larger area, then profile order; at most `max_sheets` sheets (0: as many as needed); every part at least `spacing` from the next and `margin` inside the sheet's edges; each copy turned in `rotations` equal steps (1 none, 4 every 90 degrees). A deterministic raster bottom-left fill on a grid of `resolution` (none: the larger sheet side / 400), curves chorded within `tolerance` (none: resolution / 10): the grid is conservative, so the spacing and margin always hold and it costs only density, and the answer is the same on every run and platform. One sheet size, no mirroring, a greedy order. No profiles, a size, spacing, margin or resolution negative, `rotations` 0, a margin leaving no room, a grid over 4000 cells a side, or a profile that does not close raises `BuildError`.

```python
materials() -> list[dict[str, Any]]
```
Every physical material: the built-in table — steels, stainless steels, aluminiums, titaniums, brass, copper, ABS, PLA, PETG, nylons and woods, typical handbook figures — less any a user material shadows, then the user materials in the order they were defined. Each has a `name`, a `density` in kg/m^3, and `youngs_modulus` and `yield_strength` in Pa, `poisson_ratio` and `thermal_expansion` in 1/K, each `None` where unknown. Physical only: a part's look is its colour and style. The moduli are data: nothing in the SDK analyses with them yet.

```python
material(name: str) -> dict[str, Any]
```
The physical material called `name`, any case, a user one before a built-in: `steel`, `aluminium`, `stainless steel`, `titanium`, `nylon`, `brass` and `copper` name a representative built-in. An unknown name raises `BuildError`, starting `material:`.

```python
define_material(name: str, density: float, youngs_modulus: 'float | None' = None, poisson_ratio: 'float | None' = None, yield_strength: 'float | None' = None, thermal_expansion: 'float | None' = None) -> None
```
Defines (or redefines) a user material for the whole process: `density` in kg/m^3, the moduli and yield strength in Pa, `thermal_expansion` in 1/K, the optional figures unknown when left out. It shadows a built-in of the same name, and a part whose `material` property names it weighs by its density. A density not positive, or a figure out of range, raises `BuildError`, starting `define_material:`.

```python
forget_material(name: str) -> bool
```
Removes the user material `name`; whether there was one. A built-in it shadowed shows again; a built-in cannot be removed.

```python
gear_centre_distance_involute(module: float, teeth_first: int, teeth_second: int, *, shift_first=None, shift_second=None, pressure_angle=None) -> float
```
The centre distance of two involute gears of `module`, `teeth_first` and `teeth_second` teeth, in mesh without backlash: `module (z1 + z2) / 2 cos(alpha) / cos(alpha_w)`, the working angle `alpha_w` solved from the shifts. `None` is the default: shifts 0, `pressure_angle` 20 degrees (radians). A module not positive, fewer than 4 teeth, a pressure angle outside (0, pi/4) or shifts that leave no working angle raises `BuildError`.

```python
contact_settle(driver: 'Profile', driver_pivot: Point2, driver_angle: float, follower: 'Profile', follower_pivot: Point2, previous: float, direction: int, *, limit=None, tolerance=None) -> Settle
```
Where the follower comes to rest, as a `Settle`: two profiles turning about parallel axes, the `driver` held at `driver_angle`, the `follower` urged along `direction` (+1 counter-clockwise, -1 clockwise) from `previous` — an escapement's pallet and wheel, a ratchet and its click. Each profile is drawn in its own frame, the frame's origin at its pivot: a local point `p` of a link at angle `a` lies at `pivot + R(a) p`; angles are radians. Both profiles are regions with their holes. A follower that starts penetrating recoils against `direction` to first contact; otherwise it advances to first contact or to `limit`, an absolute follower angle. Conservative advancement on the exact profiles (lines and arcs in closed form, other segments through their NURBS form) never steps over a thin feature, and the answer never penetrates: in contact the gap is within `tolerance`. `None` is the default: `limit` one full turn from `previous` along `direction`, `tolerance` `1e-9` times the larger bounding-box diagonal of the two placed profiles. A profile with no segments, a pivot, angle or `previous` not finite, a `direction` other than +1 or -1, a `limit` infinite or not strictly along `direction` from `previous`, a negative or infinite tolerance, a follower that cannot clear by turning, or no convergence within 100 000 gap evaluations raises `BuildError`.

```python
angle(a: Point3, vertex: Point3, b: Point3) -> float
```
The angle at `vertex` between the arms to `a` and to `b`, in radians 0 to pi. A point not finite, or an arm of no length, raises `BuildError`.

```python
effective_tolerance(*solids) -> float
```
The tolerance a verb given none — 0, or none where the language has it — works at over `solids`: the larger of the loosest absolute tolerance they declare (`Solid.tolerances`) and `tolerance.relative` (see `set_option`) times the largest of their sizes, never finer than their coordinates can represent. Every verb that takes a distance tolerance (booleans, fillets, shells, splits, sections, hits, meshes, curve fits, profile verbs) reads it so; the wrappers' own defaults (`0.05` for a boolean) stay what they are. 0 for no solids, or solids with nothing to size by, which a verb refuses.

```python
boxes_apart(a: Box, frame_a: FrameLike, b: Box, frame_b: FrameLike) -> bool
```
True only if box `a` at `frame_a` and box `b` at `frame_b` cannot touch — a separating axis among the boxes' face normals and edge-direction crosses; touching is not apart. Sharper than moving each box (`Box.move()`) and asking `Box.overlaps()`, which boxes the *result* on the world axes again and so can call two oriented boxes overlapping when they are not (two unit boxes, the second turned 45 degrees about z and moved 2.3 along x: their world boxes overlap, but the boxes themselves do not touch). `frame_a` or `frame_b` not twelve finite numbers or not rigid raises `BuildError`.

```python
clash(parts: Iterable[Solid], others: Iterable[Solid] | None = None, clearance: float = 0.0, tolerance: 'float | None' = 0.05, allowed: Iterable[tuple[int, int]] = ()) -> list[Clash]
```
Every pair of `parts` — or, with `others`, every part of `parts` against every part of `others` — that penetrates, touches or lies within `clearance` of the other, as `Clash` rows, the solids as they stand. It is the question `Solid.closest()` and `Collider.check()` leave open: not how far apart two parts are, nor only whether they overlap, but which pairs are in trouble and how. A row's `kind` is decided in this order: `"penetrating"` where the volumes overlap; `"touching"` where the boundaries are within `tolerance` of each other; `"too_close"` where they are apart by more than `tolerance` but less than `clearance`; `"refused"` where the pair could not be decided. A pair further apart than `clearance` gives no row, and with `clearance` 0 there are no `"too_close"` rows. `tolerance` is the meshing tolerance, absolute, in model units (0.05 by default); a distance is exact to within it. In a row `a` indexes `parts` and `b` indexes `others` (or `parts` again, when there are no `others`; then `a < b`). Rows come in pair order. `allowed` is pairs of part indices never tested — designed contacts — each exactly two integers; with `others` a pair is (index in `parts`, index in `others`). A negative or non-finite `clearance`, a `tolerance` not positive and finite, an `allowed` pair that is not two indices or one out of range, an empty `others`, or a part that is not a closed solid raises `BuildError`; the kernel's own words are prefixed `clash:`. For the same parts moved pose after pose, build a `Collider` and ask `Collider.clash()`. Whether the parts meet on the way from one pose to the next is `swept_clash`'s question.

```python
swept_clash(parts: Iterable[Solid], poses: Iterable[Iterable[FrameLike]], others: Iterable[Solid] | None = None, other_poses: Iterable[Iterable[FrameLike]] | None = None, clearance: float = 0.0, tolerance: 'float | None' = 0.05, resolution: float = 0.001, max_steps: int = 100000, allowed: Iterable[tuple[int, int]] = ()) -> list[SweptClash]
```
Every pair of `parts` — or, with `others`, every part of `parts` against every part of `others` — that penetrates, touches or comes within `clearance` of the other anywhere on a path, as `SweptClash` rows: `clash`'s question asked of the motion, not only of the poses. Each part is its own group: pose `k` of `poses` is one `Frame` (or twelve numbers) per part of `parts`, and pose `k` of `other_poses` one per part of `others`; `others` and `other_poses` go together, and the two have as many poses. The motion between poses, the guarantee, `resolution` and `max_steps` are `Collider.swept_clash()`'s; `clearance`, `tolerance` (the meshing tolerance, absolute, 0.05 by default) and `allowed` are `clash`'s, and a row's `a` indexes `parts`, its `b` `others` (or `parts` again; then `a < b`). Rows come in pair order. `others` without `other_poses` or the other way round, a different number of poses in the two, a pose with the wrong number of frames, an empty set, fewer than two poses, an `allowed` pair that is not two indices or one out of range, a part that is not a closed solid, or a bad frame, tolerance, `clearance`, `resolution` or `max_steps` raises `BuildError`; the kernel's own words are prefixed `swept_clash:`.

```python
thickness(solids: Iterable[Solid], maximum: float, sharp_angle: float = 0.0, tolerance: 'float | None' = 0.01) -> list[Thickness]
```
Every wall-thickness reading within `maximum` on `solids`, measured against each other, as `Thickness` rows by body then vertex: a `ThicknessGauge` built at `tolerance` (0.01 by default), asked `ThicknessGauge.thickness()` once and freed. Build the gauge yourself to ask more than once. `maximum` not positive and finite, `sharp_angle` negative or not finite, or a `tolerance` not positive and finite raises `BuildError`, with the gauge call's own prefix (`thickness_gauge_new:`, `thickness_gauge_measure:`).

```python
mesh_thickness(meshes: Iterable[tuple[Sequence[Point3], Sequence[Sequence[int]]]], maximum: float, sharp_angle: float = 0.0) -> list[MeshThickness]
```
The wall-thickness rule on plain meshes, measured against each other, as `MeshThickness` rows by mesh then vertex. Each of `meshes` is a pair: its points, `(x, y, z)` each, and its triangles, three indices into its own points each. From a vertex P the thickness is the distance to the nearest triangle that opposes one of P's own triangles (their normals more than 89 degrees apart) with P on or behind its plane — not a ray cast along the normal. A triangle with a vertex exactly at P is skipped; if one of those meets P's own at an interior angle under `sharp_angle` radians, P is a knife edge and reads 0. A vertex with no such triangle, or one further than `maximum`, gives no row: readings are dropped, not clamped. At the sharp rims of faceted holes it can read the wall far too thin (the distance to a neighbouring facet), an open finding. A mesh that is not such a pair, a position not finite, a triangle naming a point past its mesh, `maximum` not positive and finite, or `sharp_angle` negative or not finite raises `BuildError`.

```python
closest_points(hay: 'Iterable[Point3] | numpy.ndarray', needles: 'Iterable[Point3] | numpy.ndarray', limit: float) -> list[list[int]]
```
For each of `needles`, the indices of the `hay` points within `limit` of it, nearest first and equal distances by index — one `RTree` over `hay` answers every needle. A point within exactly `limit` counts. A `limit` negative or NaN, then the first `hay` point and the first needle with a NaN or infinite coordinate, by index, raises `BuildError`.

```python
k_neighbors(hay: 'Iterable[Point3] | numpy.ndarray', needles: 'Iterable[Point3] | numpy.ndarray', k: int) -> list[list[int]]
```
For each of `needles`, the indices of the `k` nearest `hay` points, nearest first and equal distances by index (the smaller indices win a tie at the `k`-th place); every `hay` point when `k` is over their count. The first `hay` point and the first needle with a NaN or infinite coordinate, by index, or a `k` above 1,000,000, raises `BuildError`.

### Profile

```python
class Profile
```

A closed outline with holes, in its own x/y — what gets extruded, revolved, lofted or swept. Immutable: every method returns a new one.

Its loops must be simple: an outline that crosses or touches itself (a figure-eight, a vertex landing on another side), a hole that runs into the boundary, or two holes that overlap are refused by every call that builds a face or a closed solid, naming the loops — `extrude: hole 0 crosses the boundary`. The open calls (`extrude_open`, `revolve_open`, `sweep_open`, `loft_open`) build sheets, and take such a profile as it is.

```python
Profile.rect(w: float, h: float) -> Profile
```
A `w` × `h` rectangle centred on the origin.

```python
Profile.circle(r: float) -> Profile
```
A circle of radius `r` about the origin.

```python
Profile.slot(centre: Point2, length: float, r: float) -> Profile
```
A slot (stadium) `length` long overall, with end radius `r`, centred on `centre` and running along x. `length` must exceed `2 * r`.

```python
Profile.coil_section(kind: str, size: float, diameter: float, placement: str = 'on') -> Profile
```
Fusion's coil section, drawn as `Solid.coil()` reads a profile — x the distance from the axis, y along it, centred on y 0: `kind` `"circle"` (diameter `size`), `"square"` (side `size`), `"triangle_out"` or `"triangle_in"` (side `size`, pointing away from or toward the axis), placed `"inside"`, `"on"` or `"outside"` the coil's `diameter`. Another kind or placement, a size or diameter not positive, or a section that would reach the axis raises `BuildError`.

```python
Profile.polygon(points: Iterable[Point2]) -> Profile
```
A closed polygon through the points, in order, its side back to the first point a segment of its own. At least three points.

```python
Profile.regular_polygon(centre: Point2, radius: float, sides: int, angle: float = 0.0) -> Profile
```
A regular polygon of `sides` sides (at least 3) on the circle of `radius` about `centre`, its first corner at `angle` radians from the sketch's x axis (0 by default), the rest counter-clockwise. More than a million sides raises `BuildError`.

```python
Profile.circumscribed_polygon(centre: Point2, radius: float, sides: int, angle: float = 0.0) -> Profile
```
A regular polygon of `sides` sides (at least 3) whose sides touch the circle of `radius` about `centre` — the polygon across flats, as a nut's hex is specified: its corners on the circle of `radius / cos(pi / sides)`, each side's midpoint on the circle of `radius`. The first corner is at `angle` radians from the sketch's x axis (0 by default), the rest counter-clockwise, **on the same rays as `Profile.regular_polygon()`'s corners** for the same `angle`, so the inscribed and circumscribed polygons of one circle nest corner to corner. More than a million sides raises `BuildError`.

```python
Profile.star(centre: Point2, outer: float, inner: float, points: int, angle: float = 0.0) -> Profile
```
A star of `points` tips (at least 3) on the circle of `outer` about `centre`, its inner corners on the circle of `inner` (positive, under `outer`), alternating: the first tip at `angle` radians from the sketch's x axis (0 by default), the rest counter-clockwise, each inner corner half a step on from the tip before it. `2 * points` straight sides; an `inner` not under `outer`, or more than a million points, raises `BuildError`.

```python
Profile.text(text: str, size: float = 10.0, font: str | os.PathLike[str] = '', halign: Literal['left', 'center', 'right'] = 'left', valign: Literal['baseline', 'bottom', 'center', 'top'] = 'baseline', spacing: float = 1.0, direction: Literal['ltr', 'rtl'] = 'ltr', font_bytes: bytes | None = None) -> list[Profile]
```
`text` set in a font, one profile per closed shape — a letter with its counters as holes (`o` one, `8` two; `i` is two profiles) — on the sketch plane, the baseline along x from the origin, each outline counter-clockwise and its holes clockwise, a curved side the font's own cubic Bezier kept exactly: an extruded `O` has curved walls, and writes to STEP as splines. `size` (10 by default) is roughly the height of a capital. `font` is a family, optionally with a style (`"Liberation Sans:style=Bold"`), a font file's path, or empty for the bundled Liberation Sans Regular — which also serves when the family is not found, so text never comes back empty; `font_bytes` a font file's bytes, used instead of `font` when given (a page or a phone fetches its own font). `halign` is `left` (default), `center` or `right`; `valign` `baseline` (default), `bottom`, `center` or `top`; `spacing` (1 by default) multiplies the gap between glyphs; `direction` `ltr` (default) or `rtl`. Glyphs are laid out one after another by their advance widths — no shaping, so Latin sets as expected and scripts that need ligatures or reordering do not. Empty text is an empty list. A size or spacing not positive and finite, an alignment or direction not one of those words, or font bytes that are not a font raises `BuildError`.

```python
Profile.spline(points: Iterable[Point2], degree: int = 3, weights: Iterable[float] | None = None, closed: bool = False) -> Profile
```
A spline of `degree` (3 by default) through the control polygon `points`, `weights` one per point or `None`. Open, it starts on the first point and ends on the last: an open chain, for `Solid.extrude_open()` or `Profile.chain()`. Closed, it is periodic — smooth through its own start, no corner there — and a closed profile. The degree is lowered to fit the points; a degree of zero, too few points (two open, three closed) or a weight not positive raises `BuildError`.

```python
Profile.through(points: Iterable[Point2], degree: int = 3, closed: bool = False, start_tangent: 'Point2 | None' = None, end_tangent: 'Point2 | None' = None) -> Profile
```
The planar curve of `degree` (1 to 7, 3 by default) through `points` in order, chord-length parameters (OCCT's `Geom2dAPI_Interpolate`), as a one-segment profile — the interpolation of `NurbsCurve.through()`, in the plane. `closed` makes it periodic, smooth through its own start, and the profile closes on itself; open, it starts on the first point and ends on the last, and `start_tangent` / `end_tangent` (`None` by default) are the directions it leaves and arrives along, their length not mattering. A degree out of range, too few points, a point not finite or repeating the one before, or end tangents on a closed curve raises `BuildError`.

```python
Profile.fit(points: Iterable[Point2], degree: int = 3, tolerance: float = 0.001) -> tuple[Profile, float]
```
A planar curve of `degree` (1 to 7, 3 by default) within `tolerance` (1e-3 by default) of every point, through the first and the last — least squares with as few control points as reach the tolerance (OCCT's `Geom2dAPI_PointsToBSpline`), the algorithm of `NurbsCurve.fit()` — as a one-segment open profile, beside the largest distance from a point to it: `(profile, error)`. A degree out of range, a tolerance not positive, too few points, or a tolerance that cannot be reached raises `BuildError`.

```python
Profile.equation(x: str, y: str = '0', t: 'tuple[float, float]' = (0.0, 1.0), params: 'dict[str, float] | None' = None, tolerance: 'float | None' = 0.0001, degree: int = 3, closed: 'bool | None' = None, max_points: 'int | None' = None, var: str = 't') -> tuple[Profile, float]
```
The planar curve of the formulas `x`, `y` over `t` = (`t0`, `t1`) as a one-segment profile — closed on itself where its ends meet — beside the fit's largest deviation from the formulas: `(profile, error)`. The formulas, units (angles in radians), `params`, `var`, `tolerance`, `degree`, `closed` and `max_points` are `NurbsCurve.from_equation()`'s, and so are its refusals raises `BuildError`.

```python
profile.medial_axis(tolerance: 'float | None' = None) -> list[MedialBranch]
```
The medial axis of this closed region, holes allowed (OCCT's `BRepMAT2d`): the points inside it with two or more nearest boundary points, as `MedialBranch`es running between junctions and ends — a convex corner (radius 0), a junction, or the centre of a boundary arc curving round the material. Every point lies on the axis to rounding, with its radius, its distance to the boundary; free-form sides are fitted with arcs within `tolerance` first (`None`: the profile's effective tolerance), and each branch's spline is fitted to its points within it. A region whose loops cross raises `BuildError`.

```python
Profile.path(start: Point2) -> Path
```
Start drawing an outline segment by segment at `start`; see `Path`.

```python
Profile.parabola(vertex: Point2, axis: Point2, focal: float, from_: float, to: float) -> Path
```
Start drawing on the arc of the parabola with `vertex`, axis direction `axis` and focal length `focal`, over the across-axis coordinates `from`..`to`: the path begins at the arc's first point and holds the arc as one conic segment — a reflector from rim to rim; `parabola((0, 0), (0, 1), 20, -50, 50)` is a dish 100 wide opening up. A zero axis, a focal length not positive and finite, or `from` not under `to` raises `BuildError`.

```python
Profile.chain(pieces: Iterable[Profile], tolerance: 'float | None' = 1e-06) -> Profile
```
Open profiles — paths ended open — joined end to end into one: the forge's merge. They may come in any order and either way round: each next piece is the first of the rest with an end within `tolerance` (1e-6 by default) of either end of the chain so far, reversed where that makes it meet. Every segment is kept exactly — a line a line, an arc an arc, a spline the same spline. Closed where the chain's two ends meet, otherwise an open chain. A piece that is empty, has holes, is closed on its own or meets none of the others raises `BuildError` naming it by its index.

```python
Profile.from_loops(loops: Iterable[Profile]) -> Profile
```
Closed loops, in any order, as one profile: the loop enclosing the most area is the boundary and every other a hole in it, in the order given — a sketch's rectangle and the circles drawn inside it. Each loop is a closed profile with no holes of its own, wound either way; one that closes within rounding is closed exactly. A loop that is open, empty or encloses no area, loops that cross or touch, a hole outside the boundary, or one inside another hole (an island) raises `BuildError`, naming the loops by their index.

```python
profile.close_loop() -> Profile
```
This profile closed — the forge's sketch "close": where its last segment stops short of its start (a path ended open), a straight segment back to it; where it already comes back within 1e-9 of its extent, its last segment made to land on the start exactly. A closed profile comes back as it is, and holes are closed the same way.

```python
Profile.polyline(points: Iterable[Point2], closed: bool = False) -> Profile
```
A polyline through `points` in order, a straight segment per side: an open chain, or with `closed` a side from the last point back to the first. A side of no length is kept, so a corner dragged onto its neighbour still draws. Fewer than two points (three closed) raises `BuildError`.

```python
Profile.arc(centre: Point2, r: float, a0: float, a1: float) -> Profile
```
The arc of radius `r` about `centre` from angle `a0` counter-clockwise to `a1` (radians from the sketch's x axis): one exact arc, open, the sweep taken the counter-clockwise way round. Equal angles are the whole circle, closed, starting at `a0` — a circle anywhere on the sketch. A radius not positive and finite raises `BuildError`.

```python
Profile.arc_through(start: Point2, through: Point2, end: Point2) -> Profile
```
The arc from `start` through `through` to `end`: one exact arc leaving the start, open — the circle through the three points, swept the way round that passes `through`. Three points in a line raises `BuildError`.

```python
Profile.section(designation: str) -> Profile
```
The section table's `designation` (see `section_names`; case and spaces ignored) as an exact profile centred on its bounding box, its depth `h` along y: tubes with their hole, every root and toe radius a true arc. A designation the table does not hold raises `BuildError`.

```python
Profile.section_custom(kind: str, h: float, b: float, t: float, tf: float = 0.0, r1: float = 0.0, r2: float = 0.0) -> Profile
```
A section of `kind` (`square_tube`, `rect_tube`, `round_tube`, `angle`, `channel` or `i_beam`) from its dimensions, drawn as `Profile.section()` draws the table's: depth `h`, width `b`, wall or web `t`, flange `tf` (channels and I-beams), root radius `r1` and toe radius `r2` (a tube's outer corner radius is `r1`, its inner `r1 - t`). Dimensions that draw no section raises `BuildError`.

```python
Profile.gear_involute(module: float, teeth: int, *, pressure_angle=None, shift=None, addendum=None, dedendum=None, root_fillet=None, backlash=None, tolerance=None) -> GearProfile
```
An involute spur gear of `teeth` teeth of `module`, tooth 0 centred on the sketch's x axis, as a `GearProfile`: the flanks NURBS within `tolerance` of the true involute, the tips, root fillets and root arcs exact — one closed outline that extrudes, cuts and exports as any other. `None` is the default: `pressure_angle` 20 degrees (radians), `shift` 0, `addendum` 1 and `dedendum` 1.25 (factors of the module), `root_fillet` `0.38 module`, `backlash` 0 (taken off this gear's tooth), `tolerance` `1e-4 module`. Undercut is flagged in the report, not drawn. Fewer than 4 teeth, a module not positive, a pressure angle outside (0, pi/4), a pointed tooth or a root fillet that does not fit raises `BuildError`; `gear_centre_distance_involute` places its mate.

```python
Profile.gear_wheel_cycloidal(module: float, teeth: int, pinion_leaves: int, *, thickness=None, addendum=None, dedendum=None, root_fillet=None, tolerance=None) -> GearProfile
```
A cycloidal clock wheel of `teeth` teeth of `module` driving a pinion of `pinion_leaves` leaves, tooth 0 centred on the sketch's x axis, as a `GearProfile`: addendum flanks within `tolerance` of the true epicycloid rolled by a circle of half the pinion's pitch radius, radial dedendum flanks, fillets and root arcs exact. `None` is the default: `thickness` `pi module / 2`, `addendum` up to the flanks' crossing with the point rounded, `dedendum` 1.57 (a factor of the module), `root_fillet` `0.25 module`, `tolerance` `1e-4 module`. The centre distance to the pinion is the two reports' pitch radii added. A pinion of under 6 leaves, a wheel no larger than it, a size not positive or a fillet that does not fit raises `BuildError`.

```python
Profile.gear_pinion_cycloidal(module: float, leaves: int, wheel_teeth: int, *, thickness=None, tip='round', clearance=None, root_fillet=None, tolerance=None) -> GearProfile
```
A cycloidal clock pinion of `leaves` leaves of `module` driven by a wheel of `wheel_teeth` teeth, leaf 0 centred on the sketch's x axis, as a `GearProfile`: radial flanks inside the pitch circle and a `tip` `"round"` (a semicircle of half the leaf thickness) or `"ogive"` (the epicycloid, truncated at `0.855 module`). `None` is the default: `thickness` `1.05 module` (6 to 10 leaves) or `1.25 module`, `clearance` `0.4 module` below the wheel's addendum, `root_fillet` `0.25 module`, `tolerance` `1e-4 module`. Under 6 leaves, a wheel no larger than the pinion, a size not positive, a negative clearance, a tip that is neither or a fillet that does not fit raises `BuildError`.

```python
Profile.ellipse(centre: Point2, rx: float, ry: float) -> Profile
```
The ellipse about `centre` with semi-axes `rx` along x and `ry` along y, closed: four exact quarter conics, counter-clockwise from the point `rx` along x. A semi-axis not positive and finite raises `BuildError`.

```python
Profile.from_beziers(beziers: Iterable[float], recognise: bool = True) -> Profile
```
Rational cubic Béziers end to end as one open profile — sixteen numbers each, `x y z w` per control point (the point, then its weight), the record `Profile.beziers()` hands back. With `recognise` (the default) a straight Bézier becomes an exact line and a circular one an exact arc, so a trim, an extrusion or a fillet meets lines and cylinders; without it every Bézier is kept as the exact cubic it is, and `Profile.chain()` or `Profile.close_loop()` hands the same Béziers back. No Béziers, a number not finite or a weight not positive raises `BuildError`.

```python
profile.beziers(frame: 'FrameLike | None' = None) -> tuple[float, ...]
```
This profile as rational cubic Béziers, sixteen numbers each — `x y z w` per control point, the point and its weight: a line one straight Bézier, an arc exact conic pieces of a quarter turn or less, a free-form side its own decomposition; the outline from its start, then each hole's. On the sketch plane (z = 0), or with `frame` carried onto that frame's plane — what a page draws a curve with.

```python
profile.bezier_segments() -> tuple[int, ...]
```
For each Bézier `Profile.beziers()` gives, the index of the segment it came from: the outline's segments from 0, then each hole's numbered on. What a click on a profile the View shows names.

```python
Profile.loops(pieces: Iterable[Profile], tolerance: 'float | None' = 1e-06) -> list[list[int]]
```
The closed loops among `pieces`, each read by its two ends, the way a CAD sketch finds them: ends meet within `tolerance`; a loop is a chain of pieces through corners where exactly two ends meet (a corner of three or more is ambiguous, and no loop runs through it); a piece whose own ends meet, a closed one included, is a loop of its own. Each loop is its pieces' indices in the order it runs, from its lowest; each piece is in at most one. A piece with holes or nothing drawn raises `BuildError`.

```python
Profile.chain_order(pieces: Iterable[Profile], tolerance: 'float | None' = 1e-06) -> list[tuple[int, bool]]
```
The order `Profile.chain()` takes `pieces` in, from the chain's start to its end: per piece its index and whether it was turned round to meet — what reorders a sketch's own curve list to match the chained profile. Refused as `Profile.chain()` is.

```python
Profile.from_pieces(pieces: 'str | Sequence[dict[str, Any]]', closed: bool = False, tolerance: 'float | None' = None) -> Profile
```
A profile from piece definitions in the `curve.polycurve` grammar — a line `{kind, x0, y0, x1, y1}`, an arc through `xm, ym`, a circle, an ellipse, a rect, a polygon, a polyline or a spline — each made exact, put in chain order and turned to run on, joined where ends meet within `tolerance` (none: the pieces' effective tolerance). Closed where the chain's ends meet, or with a closing side when `closed` asks. What `Profile.pieces_json()` writes reads back to the same profile. A piece it cannot read, or pieces that do not chain, raises `BuildError`, naming the piece by index.

`pieces` a list of dicts or their JSON text.

```python
profile.pieces_json() -> list[dict[str, Any]]
```
This profile's outline as piece definitions, one per segment from its start: a line `{x0, y0, x1, y1}`, an arc `{x0, y0, xm, ym, x1, y1}` through its middle (a whole circle as two halves), anything else a cubic `spline` piece per Bézier — what an app stores and edits, and what `Profile.from_pieces()` reads back. A profile with holes raises `BuildError`.

Parsed: a list of dicts.

```python
Profile.fillet_corner(a: 'Profile', b: 'Profile', radius: float, tolerance: 'float | None' = None) -> dict[str, Any]
```
A sketch fillet between two open profiles that meet at an end, within `tolerance`: both cut back to the tangent points, each still running the way it ran, and the arc from the first's side to the second's, all as pieces `Profile.from_pieces()` reads — `{a, b, arc}`. Profiles that do not meet at an end, run straight on or fold back, or a radius that does not fit, raises `BuildError`.

Parsed: a dict.

```python
profile.bounds() -> tuple[float, float, float, float]
```
The exact box of this profile in its sketch — min x, min y, max x, max y — over the outline and the holes, from the curves' own extremes rather than their control points: an arc's bulge is in it, a spline's control polygon is not.

```python
profile.reversed() -> Profile
```
This profile walked the other way, as a new one: its end the new start, its segments in reverse order, each turned round; each hole turned round in place. Twice is the profile.

```python
profile.pieces(cutters: Iterable[Profile], tolerance: 'float | None' = 1e-06) -> list[Profile]
```
This curve cut where the `cutters` cross, touch or run along it — the sketch trim's pieces: in order along the curve from its start, each an open profile of portions of this one's own segments (a line's stretch a line, an arc's an arc, a spline's the same spline over part of its domain, nothing refitted). One piece, this curve, where nothing cuts it; a closed curve's piece round its start is one piece. Cuts closer than `tolerance` to each other fold onto one. A curve with no segments raises `BuildError`.

```python
profile.trim(cutters: Iterable[Profile], piece: int, tolerance: 'float | None' = 1e-06) -> list[Profile]
```
This curve with piece `piece` of `Profile.pieces()` taken away — the sketch trim, the forge's: what is left, as open profiles. One for a closed curve (its other pieces run together from where the removed one ended), the stretches before and after for an open one, none where the piece was the whole curve. A piece the curve does not have raises `BuildError`.

```python
profile.with_hole(hole: 'Profile') -> Profile
```
This outline with `hole` cut out of it.

```python
profile.insert_vertex(s: float) -> Profile
```
This outline with a vertex inserted at arc length `s` along its outer loop (or open path) from its start: the segment there split exactly into two of its own kind (a line two lines, an arc two arcs, a Bezier two Beziers, a conic two conics, a NURBS two NURBS). Holes and colour kept. Within 0.01 of an existing vertex or past an open path's end raises `BuildError`.

```python
profile.remove_vertex(i: int) -> Profile
```
This outline with vertex `i` (where segment `i` starts) removed, the segments on each side merged: two lines into a line, otherwise one cubic Bezier keeping the outer handles' directions. Holes and colour kept. An arc, conic or NURBS neighbour, an end of an open path, or a loop that would drop under 3 segments raises `BuildError`.

```python
profile.smooth_vertex(i: int, smooth: bool = True) -> Profile
```
This outline with vertex `i` made a smooth curve point (both neighbours cubics, the handles at `i` on one line parallel to the chord from the previous vertex to the next, each a third of its own segment's chord) or, with `smooth` false, a corner (the handles at `i` moved onto the vertex; a cubic left straight becomes a line). Holes and colour kept. An arc, conic or NURBS neighbour or an end of an open path raises `BuildError`.

```python
profile.common(other: Profile, tolerance: 'float | None' = 1e-06) -> list[Profile]
```
The region this outline and `other` share, both read in one plane, as a list of zero or more profiles — each boundary counter-clockwise, each hole clockwise, arcs and splines kept exact. An arc kept from an input can still come out split at that input's own seam point (two circles' lens is four arcs, one pair per circle) — exact, not an approximation. Two loops of a result may touch at a point (two holes whose corners meet, one from each input): a right point set that the verbs needing simple loops — `Solid.extrude()`, a boolean taking it as an input — refuse. Both must be closed and simple; no shared area is an empty list. A `tolerance` not positive and finite, an outline open or crossing itself, a `tolerance` too fine for these outlines (following their arcs and splines to a tenth of it would take more than 8 million points, about 128 MB), and, as a defect rather than an outcome, a result that fails to close, raises `BuildError`.

```python
profile.translate(dx: float, dy: float) -> Profile
```
This outline moved by (`dx`, `dy`).

```python
profile.rotate(centre: Point2, radians: float) -> Profile
```
This outline turned `radians` (counter-clockwise) about `centre`.

```python
profile.scale(centre: Point2, sx: float, sy: float) -> Profile
```
This outline scaled by `sx`, `sy` about `centre`. An arc stays an arc where the two are equal in size, and becomes exact conics (rational quadratics) otherwise; a negative factor mirrors across that axis, and a zero one raises `BuildError`.

```python
profile.mirror(point: Point2, direction: Point2) -> Profile
```
This outline reflected across the line through `point` along `direction`; each arc's sense turns. A zero `direction` raises `BuildError`.

```python
profile.transform2d(m: 'Sequence[float]') -> Profile
```
This outline under the 2D affine map `m`, six numbers row-major (2×3): `x' = m0·x + m1·y + m2`, `y' = m3·x + m4·y + m5`. Lines, Béziers, conics and NURBS map by their points, exactly; a singular map raises `BuildError`.

```python
profile.coloured(colour: Colour) -> Profile
```
A new outline coloured (r, g, b), each 0..1, `"#rgb"`, `"#rrggbb"` or a CSS colour name (`"tomato"`, `"RebeccaPurple"`): how it is drawn. The verbs that make a profile from one carry it (`translate`, `round`, `with_hole` keeps the outer's, `chain` and `from_loops` the first's); a solid made from it takes nothing — colour a solid with `Solid.coloured()`.

```python
profile.colour: tuple[float, float, float] | None  (property)
```
The outline's colour as (r, g, b), or none.

```python
profile.round(radius: float, corners: Iterable[int] | None = None, open: bool = False) -> Profile
```
This outline with its corners rounded by `radius`: at each corner both segments are cut back — lines, arcs and splines alike, each staying the curve it was — and an exact arc tangent to both goes between them. A corner the two run straight on through is no corner. With no `corners` every corner is rounded, the holes' too; a list picks corners of the outline — corner `k` is where segment `k` ends, and a picked corner that runs straight on is refused. `open` reads the profile as an open chain whose two ends stay square. A radius that does not fit raises `BuildError` naming the corner.

```python
profile.to_arcs(tolerance: 'float | None' = 0.01) -> Profile
```
This profile with every free-form side (a Bezier, a conic, a NURBS) replaced by lines and arcs within `tolerance` of it — what a G-code writer can say. Lines and arcs pass through as they are, every loop closes on itself exactly, holes are converted the same way. `tolerance` (0.01 by default) not positive and finite, or a spline that does not evaluate, raises `BuildError`.

```python
profile.offset(distance: float, tolerance: 'float | None' = 0.01, corner: Literal['round', 'sharp', 'smooth', 'chamfer'] = 'round') -> list[Profile]
```
This profile grown by `distance` (shrunk where it is negative), as zero or more profiles, all lines and arcs: outward corners rounded by `|distance|`, holes moving against the boundary (a hole shrinks as the profile grows). Free-form sides are fitted to `tolerance` first (`Profile.to_arcs()`). A shrink that eats the whole profile is an empty list. `corner` styles every corner where the moved sides part: round (the arc about the corner, the default), sharp (the sides extended along their tangents until they meet; chamfered past a miter of 100 times the distance), smooth (the parabola tangent to both sides, an exact conic) or chamfer (a line across). A `distance` not finite, a `tolerance` (0.01 by default) not positive and finite, a loop with no sides, loops that cross or touch, or another style, raises `BuildError`.

```python
profile.offset_open(distance: float, tolerance: 'float | None' = 0.01, corner: Literal['round', 'sharp', 'smooth', 'chamfer'] = 'round', end: Literal['none', 'flat', 'round'] = 'none') -> list[Profile]
```
This profile read as an open chain (its implicit closing side and holes ignored), offset by `distance`. With no end style: the one-sided offset, open chains moved `distance` to the right of travel (negative, the left), the overlaps at inside corners trimmed. Ends flat or round: the closed outline both sides at `|distance|`, each end capped by a line across or a half circle. `corner` styles the joins as `Profile.offset()` does. A `distance` not finite (or 0 with ends), a chain with no sides, or another style, raises `BuildError`.

```python
profile.union(other: Profile, tolerance: 'float | None' = 1e-06) -> list[Profile]
```
The region this outline or `other` covers, both read in one plane, as zero or more profiles — each boundary counter-clockwise, each hole clockwise, arcs and splines kept exact. Both must be closed and simple; refused as `Profile.common()` is.

```python
profile.difference(other: Profile, tolerance: 'float | None' = 1e-06) -> list[Profile]
```
The region of this outline that `other` does not cover, as zero or more profiles, exact as `Profile.union()`; refused as `Profile.common()` is.

```python
Profile.regions(profiles: 'Iterable[Profile]', tolerance: 'float | None' = 1e-06) -> list[Profile]
```
Every region the closed `profiles` split the plane into, each once, exact: two overlapping squares are three regions. Which inputs hold a region: those it `Profile.relationship()`s as inside or equal. A boolean's refusal raises `BuildError` naming the input.

```python
profile.hatch_lines(pattern: str = 'ANSI31', angle: float = 0.0, scale: float = 1.0) -> list[tuple[tuple[float, float], tuple[float, float]]]
```
The segments a pattern hatch of this outline draws (OCCT's `Hatch_Hatcher`, `Geom2dHatch`): the region filled, holes left out, `pattern` (`ANSI31`, `ANSI37`, `ANSI32` or its alias `STEEL`) turned `angle` radians with its spacing times `scale`, read in the profile's units as millimetres (ANSI31's lines are 3.175 apart); each segment as its two ends. What `Page.add_hatch()` draws. An unknown pattern or a scale not positive raises `BuildError`.

```python
profile.hatch(pattern: str = 'ANSI31', angle: float = 0.0, scale: float = 1.0, pat: 'str | None' = None, frame: 'FrameLike | None' = None) -> Hatch
```
This outline hatched as a `Hatch`: `pattern` a built-in name (`ANSI31` by default) or, with `pat` `.pat` text, one of its patterns by name; turned `angle` radians, spacing times `scale`, on `frame` (the world's xy by default; the profile's coordinates are the frame's). An unknown pattern (the error names the `.pat`'s), a scale not positive or `.pat` text that does not parse raises `BuildError`.

```python
profile.contains(point: Point2, tolerance: 'float | None' = 1e-06) -> Literal["inside", "outside", "on"]
```
Where `point` lies against this closed outline: on within `tolerance` of any loop (holes included; the distance exact to lines, arcs and splines), else inside or outside by the even-odd rule. An open chain is read closed by its implicit side. A profile with no segments or a point not finite raises `BuildError`.

```python
profile.relationship(other: Profile, tolerance: 'float | None' = 1e-06) -> str
```
How this closed outline's region stands to `other`'s: disjoint (no point in common), touching (the boundaries meet, the interiors do not overlap), overlapping (the interiors overlap and neither holds the other), a inside b (this one inside `other`), b inside a, or equal (one region, to the tolerance). An input open or crossing itself raises `BuildError`.

```python
profile.deviation(other: Profile, tolerance: 'float | None' = 1e-06) -> Deviation
```
The largest and smallest distance between this outline and `other`'s (every loop), both ways round, with the two points of each: a `Deviation`. Every figure within `tolerance` of the true one. A profile with no segments or a spline that does not evaluate raises `BuildError`.

```python
profile.reduce_segments(tolerance: 'float | None' = 0.01, open: bool = False) -> Profile
```
This outline with every run of consecutive straight segments simplified by Douglas–Peucker within `tolerance`: a vertex goes where the run stays within `tolerance` of it. Arcs, splines and the ends of every run are kept. `open` reads it as an open chain.

```python
profile.merge_colinear(angle_tolerance: float = 1e-09, open: bool = False, include_seam: bool = True) -> Profile
```
This outline with neighbouring segments that are one curve made one: two lines turning less than `angle_tolerance` radians, two arcs on one circle turning one way (never a full circle). `include_seam` merges a closed loop's last and first segments too. An angle outside [0, pi) raises `BuildError`.

```python
profile.break_at_kinks(angle: float, open: bool = False) -> list[Profile]
```
The outer loop cut into open pieces wherever the direction of travel turns by more than `angle` radians at a joint. A closed loop with no kink comes back whole; with kinks, as open pieces starting at its first. An angle outside [0, pi] or no segments raises `BuildError`.

```python
profile.is_convex(strict: bool = False) -> bool
```
Whether this closed outline is convex: no holes, and its outer loop turns one way only (every joint, arc and spline) through one full turn. `strict` also refuses a joint between two lines that does not turn.

```python
profile.make_closed(tolerance: 'float | None' = 1e-06) -> Profile
```
This open chain closed by moving its end onto its start where the two are within `tolerance`: a line's end moves, an arc's centre moves onto the bisector of its new chord, a Bézier's end moves with its last inner control point, a spline's last control point moves. A wider gap, or a chain that closed would enclose nothing, raises `BuildError`.

```python
profile.with_seam(point: Point2) -> Profile
```
This closed outline with its outer loop restarted at its point nearest `point`: the segment there split exactly and the loop rotated; a point at a joint rotates it without a split. Holes kept.

```python
profile.document_path() -> dict[str, Any]
```
This profile as its exact segments, as a `Document`'s `profile.path` node holds it: a record of its `start`, its `segments` (each a `line`, `arc`, `bezier`, `conic` or `nurbs` with its points, weights and knots, never flattened), its `holes` and its `colour`. What `Document.add_profile()` puts in a document.

```python
profile.polylines(tolerance: 'float | None' = 0.05) -> list[numpy.ndarray]
```
The outline, then each hole, as polylines at z = 0 within `tolerance` of its arcs and splines — what a viewer draws it with. A closed loop repeats its first point at the end; an open chain (a profile ended open) stays open. Views, like `Solid.mesh()` — copies in Node, Godot and Python.

```python
profile.show(tolerance: float = 0.05) -> None
```
Draw the outline and holes with the viewer in use, from the top by default. Keywords as `Solid.show()`; `edges=` is ignored, the lines being the whole picture. With the GPU library (`import cadaclysm.view.wgpu`) the drawing replaces what one shared window shows and stays live — at the REPL, in IPython and in Jupyter by themselves, in a script until it exits; `cadaclysm.view.View` draws several items or several windows.

```python
profile.svg(path: FilePath | None = None, *, view='top') -> str | None
```
This profile's own loops as SVG: a line a line, an arc an arc, a spline the NURBS' own Béziers — exact curves, nothing flattened to the polyline `Profile.polylines()` samples. The keywords are `svg`'s own, except `view=` defaults to `top` here rather than `iso`: a profile lies in z = 0, so its own plane is already the page and it reads flat and true. In the languages whose options are a struct (view already `iso`, not nullable), that default holds only when no options value is passed at all — pass one for anything else and its own `view` applies. With `path`, writes the file and returns `None`; without, returns the SVG text. raises `BuildError` on a refused option or a failed write.

```python
profile.length(accuracy: float = 0.0) -> Length
```
The perimeter of the outer loop — holes are not counted — as a `Length`: its exact curves measured to the relative `accuracy`, 0 asking for `measure.default_accuracy` (see `set_option`). An accuracy of NaN, infinite or 1 or more raises `BuildError`.

```python
profile.area_properties(accuracy: 'float | None' = None) -> AreaProperties
```
The region's area properties in the profile's own plane, as an `AreaProperties`: the outer loop less its holes, whatever their winding — Fusion's `Profile.areaProperties`, Rhino's `AreaMassProperties` of closed planar curves. Lines and arcs in closed form, polynomial splines exactly, rational ones to the relative `accuracy` (none or 0: 1e-9). An accuracy outside (0, 1), or a hole with holes of its own, raises `BuildError`.

```python
profile.point_at_length(s: float, accuracy: float = 0.0) -> At
```
The point at arc length `s` along the outer loop, as an `At`: `s` is absolute, measured from the loop's start, and lies in `[0, length]` (see `Profile.length()`) — past either end by no more than the length's own error is that end, further raises `BuildError`. The sample names its side in `segment`, and `parameter` is that side's own: a line's 0 to 1, an arc's angle about its centre (a clockwise arc's angle decreasing along it), a spline's parameter. `accuracy` is relative, 0 or less asking for `measure.default_accuracy`; NaN, infinite or 1 or more raises `BuildError`.

```python
profile.divide_by_count(n: int, accuracy: float = 0.0) -> list[At]
```
The outer loop in `n` pieces of equal arc length, as a list of `At`: a profile is closed, so `n` samples from its start, never the start again. `n` is 1 to 1,000,000; `accuracy` as `Profile.point_at_length()`.

```python
profile.divide_by_length(step: float, accuracy: float = 0.0) -> list[At]
```
Samples of the outer loop every `step` of arc length from its start, as a list of `At`: the last piece is whatever is left over, kept short, and the start is never repeated. `step` is positive and finite and may give at most 999,999 steps; `accuracy` as `Profile.point_at_length()`.

### Path

```python
class Path
```

An outline drawn a segment at a time — lines, arcs, Béziers, NURBS — then closed into a `Profile`. Ending it consumes the builder.

```python
path.line_to(x: float, y: float) -> Path
```
A straight segment to (`x`, `y`).

```python
path.arc_to(x: float, y: float, centre: Point2, ccw: bool = True) -> Path
```
A circular arc to (`x`, `y`) about `centre`, counter-clockwise unless `ccw` is `False`.

```python
path.bezier_to(c1: Point2, c2: Point2, to: Point2) -> Path
```
A cubic Bézier through control points `c1`, `c2` to `to`.

```python
path.conic_to(x: float, y: float, control: Point2, weight: float) -> Path
```
A conic arc to (`x`, `y`) through the control point `control` with middle `weight`: under 1 an elliptical arc, 1 a parabola, over 1 a hyperbola — the rational quadratic Bézier, kept exact. A weight not positive and finite, an end on the current point, or a control point on the chord raises `BuildError`.

```python
path.parabola_to(x: float, y: float, control: Point2) -> Path
```
A parabolic arc to (`x`, `y`) whose end tangents meet at `control`: `Path.conic_to()` with weight 1.

```python
path.hyperbola_to(x: float, y: float, control: Point2, weight: float) -> Path
```
A hyperbolic arc to (`x`, `y`) through `control` with middle `weight` over 1; a weight of 1 or under raises `BuildError`.

```python
path.parabola_by_vertex(x: float, y: float, vertex: Point2) -> Path
```
The parabolic arc to (`x`, `y`) whose vertex is `vertex`: the axis and focal length are solved from the two ends. A vertex on the chord, or one no parabola through both ends has (the vertex must be the arc's extreme point), raises `BuildError`.

```python
path.parabola_by_focus(x: float, y: float, focus: Point2) -> Path
```
The parabolic arc to (`x`, `y`) whose focus is `focus`: of the two parabolas through the ends with that focus, the one whose vertex lies between the ends' projections, then the one whose arc cups the focus (the focus between the arc and its chord), then the more symmetric; with the focus beyond the chord that is the arch over the ends, not the shallow dish — draw that one with `Profile.parabola()`. A focus on the chord raises `BuildError`.

```python
path.nurbs_to(control: Iterable[Point2], knots: Sequence[float], degree: int, weights: Iterable[float] | None = None) -> Path
```
A NURBS segment: `control` is every control point after the current one, the endpoint last; `knots` the full knot vector; `weights` one per control point including the current one, or `None` for a non-rational curve.

```python
path.end() -> Profile
```
Close the outline back to its start and return the `Profile`.

```python
path.end_open() -> Profile
```
The path as it stands, not closed: an open chain for `Solid.extrude_open()`, `Solid.sweep_open()` or `Solid.loft_open()`.

### SweepPath

```python
class SweepPath
```

The 3D path a profile is carried along by `Solid.sweep()`: lines and circular arcs. Sweeping only borrows it, so one path can be swept many times; close it when done.

```python
SweepPath.at(point: Point3) -> SweepPath
```
Start a path at a 3D point.

```python
SweepPath.along(curve: Profile, frame: FrameLike, tolerance: 'float | None' = 0.05, open: bool = True) -> SweepPath
```
The path a 2D chain (usually from `Path.end_open()`) draws on `frame`: a line a straight piece, an arc a circular one, a Bézier or spline fitted with biarcs — arcs tangent to each other and to the curve — within `tolerance`, so the path is tangent throughout and the sweep exact along it. `open` false closes the path back to its start.

```python
SweepPath.along_composite(chain: 'CompositeCurve', tolerance: 'float | None' = None) -> SweepPath
```
The path a `CompositeCurve` runs along: a straight piece a straight piece, a piece on a circle (within `tolerance`) an exact arc, and any other piece fitted with 3D biarcs — arcs tangent to each other and to the curve at both ends — halved until each is within `tolerance` (none: the tolerance the chain was made at). Corners are the chain's own: a sweep mitres one between two straight pieces and refuses one beside a curved piece.

```python
sweepPath.line_to(point: Point3) -> SweepPath
```
A straight piece to a 3D point.

```python
sweepPath.arc(centre: Point3, axis: Point3, angle: float) -> SweepPath
```
Turn `angle` radians (in [-2π, 0) or (0, 2π]; a negative angle turns the other way) about the axis through `centre` along `axis`.

```python
sweepPath.close() -> None
```
Free the path.

### Slant

```python
class Slant
```

A plane a `Solid.extrude_between()` starts or ends on, read as a height over the sketch plane at each point: `at + grad · (x, y)`. Flat for an ordinary cap; sloped for a mitre.

```python
slant.at  (attribute)
```
The height at the sketch origin.

```python
slant.grad  (attribute)
```
The slope in x and y.

```python
Slant.flat(at: float) -> Slant
```
A flat plane at height `at`.

```python
Slant.of_plane(frame: FrameLike, point: Point3, normal: Point3) -> Slant
```
The plane through `point` square to `normal`, as heights over `frame`. A plane that contains the extrusion direction has no height and raises `BuildError`.

### FeatureBound

```python
class FeatureBound(NamedTuple)
```

Where one side of a feature ends (`Solid.extrude_feature()`, `Solid.revolve_feature()`, `Solid.sweep_feature()`): `kind` none (no second side; a sweep's whole path), distance, through all (past the bound body's box; a revolution's full turn), to next (the next change between air and material), to face, to body, to point (the plane through it square to the sweep; a revolution's half-plane through the axis and it) or to plane; `offset` runs past the bound along the sweep (negative, short of it). The default is none; build the others with the constructors.

```python
FeatureBound.distance(value: float) -> FeatureBound
```
A side `value` long.

```python
FeatureBound.through_all() -> FeatureBound
```
Past the bound body's box.

```python
FeatureBound.to_next() -> FeatureBound
```
Up to the next change between air and material.

```python
FeatureBound.to_face(face: int, offset: float = 0.0) -> FeatureBound
```
Up to the bound body's `face` (a plane, cylinder, sphere or torus), moved `offset`.

```python
FeatureBound.to_body(offset: float = 0.0) -> FeatureBound
```
Up to the bound body, moved `offset`.

```python
FeatureBound.to_point(point: 'Point3', offset: float = 0.0) -> FeatureBound
```
Up to the plane through `point` square to the sweep, moved `offset`.

```python
FeatureBound.to_plane(point: 'Point3', normal: 'Point3', offset: float = 0.0) -> FeatureBound
```
Up to the plane through `point` square to `normal`, moved `offset`.

### FeatureSpec

```python
class FeatureSpec(NamedTuple)
```

One feature for `Solid.extrude_feature()`, `Solid.revolve_feature()` and `Solid.sweep_feature()`: `side1` along the sweep and `side2` the other way (each a `FeatureBound`, side two none by default); `operation` new body, join, cut or intersect against the target; `start` profile, offset (`start_offset` along the sweep) or face (on the bound body's `start_face`, moved `start_offset`) — an extrusion's only; thin walls `thin_inside` in from a closed profile's loops and `thin_outside` out (left and right of an open chain), both 0 for a full section.

```python
FeatureSpec.symmetric(total: float, operation: str = 'new_body') -> FeatureSpec
```
A mid-plane feature: `total` split evenly either side of the profile.

### Frame

```python
class Frame
Frame(origin: Point3, x: Point3, y: Point3, z: Point3)  # the constructor
```

A frame built for you instead of twelve numbers typed out: an origin and three unit axes, square to each other and right-handed (z = x × y). It goes wherever a `frame` does. Immutable. The constructor takes the origin and the three axes, normalises them, and raises `BuildError` when they are not square or not right-handed.

```python
Frame.xy(origin: Point3 = (0, 0, 0)) -> Frame
```
The world XY plane through `origin`: z up.

```python
Frame.xz(origin: Point3 = (0, 0, 0)) -> Frame
```
The world XZ plane through `origin`: x along X, y along Z, so z is -Y.

```python
Frame.yz(origin: Point3 = (0, 0, 0)) -> Frame
```
The world YZ plane through `origin`: x along Y, y along Z, so z is +X.

```python
Frame.at(origin: Point3, normal: Point3, x: Point3 | None = None) -> Frame
```
The plane through `origin` square to `normal`, which becomes the frame's z (it need not be unit). Its x axis is `x` laid onto that plane; with none, world X laid onto it, or world Y when the normal is within about 25° of X — the axes `Solid.face_frame()` gives a face facing `normal`. So a normal along +Z, -Y or +X gives exactly `Frame.xy()`, `Frame.xz()` or `Frame.yz()`. A zero normal, or an `x` along the normal, raises `BuildError`.

```python
Frame.of(frame: FrameLike) -> Frame
```
Twelve numbers — what `Solid.face_frame()` hands back — as a checked frame, to read its axes or move it.

```python
Frame.midplane(a: FrameLike, b: FrameLike) -> Frame
```
The plane midway between the planes of frames `a` and `b`: for parallel planes the one halfway between, on `a`'s axes; for planes that meet, the plane bisecting them through the line they meet on, its x along that line.

```python
Frame.through(p: Point3, q: Point3, r: Point3) -> Frame
```
The plane through the points `p`, `q` and `r`: its origin `p`, its x towards `q`, its z the normal the three turn about counter-clockwise. Three points on one line raises `BuildError`.

```python
frame.origin: tuple[float, float, float]  (property)
frame.x: tuple[float, float, float]  (property)
frame.y: tuple[float, float, float]  (property)
frame.z: tuple[float, float, float]  (property)
```
The origin and the three axes, each three numbers.

```python
frame.translate(dx: float, dy: float, dz: float) -> Frame
```
This frame moved by (`dx`, `dy`, `dz`) in world coordinates.

```python
frame.offset(distance: float) -> Frame
```
This frame moved `distance` along its own z: `Frame.xy().offset(5)` is the XY plane at z = 5.

```python
Frame.fit(points: 'Iterable[Point3]') -> tuple[Frame, float]
```
The least-squares plane through `points` (three or more, not all on one line) as a frame, and the largest distance any point lies off it: `(frame, deviation)`. Fewer points, or points on one line, raises `BuildError`.

```python
frame.flip() -> Frame
```
The same plane facing the other way: x and y swapped, z reversed.

```python
frame.rotate(radians: float, axis: Point3) -> Frame
```
This frame turned `radians` about `axis` through its origin, right-handed.

```python
frame.to_local(p: Point3) -> tuple[float, float, float]
```
The point `p` in this frame's coordinates.

```python
frame.closest_point(p: Point3) -> tuple[float, float, float]
```
The point `p` dropped onto the frame's plane along its z.

```python
frame.distance_to(p: Point3) -> float
```
How far `p` lies above the frame's plane, along its z: negative below.

```python
Frame.axis_of_planes(a: FrameLike, b: FrameLike) -> Ray
```
The line where the planes of frames `a` and `b` meet, as a `Ray`: its point nearest the world origin and its direction `a.z × b.z`, unit. Parallel planes raises `BuildError`.

```python
Frame.point_three_planes(a: FrameLike, b: FrameLike, c: FrameLike) -> tuple[float, float, float]
```
The point the planes of frames `a`, `b` and `c` share. Planes that meet in no single point raises `BuildError`.

### Transform

```python
class Transform
```

An affine map of space: a 4×4 matrix, row-major, its bottom row `0 0 0 1` (a projective one raises `BuildError`). Immutable, with nothing to free; it iterates as its 16 numbers. `a @ b` is `a` after `b`. The constructors and decompositions are the library's own, so every language computes them alike. A frame argument is a `Frame` or 12 numbers: one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`.

```python
Transform.from_rows(rows: 'Iterable[float]') -> Transform
```
The map 16 numbers state, row-major, or four rows of four.

```python
Transform.identity() -> Transform
```
The map that moves nothing.

```python
Transform.translation(v: Point3) -> Transform
```
`p + v`.

```python
Transform.rotation(point: Point3, direction: Point3, radians: float) -> Transform
```
A turn of `radians` about the line through `point` along `direction`, right-handed.

```python
Transform.mirror(plane: FrameLike) -> Transform
```
The reflection across `plane`, its z the normal.

```python
Transform.scale(centre: Point3, k: float) -> Transform
```
A uniform scale by `k` about `centre`.

```python
Transform.scale_xyz(frame: FrameLike, sx: float, sy: float, sz: float) -> Transform
```
A scale by `sx`, `sy`, `sz` along `frame`'s axes, about its origin.

```python
Transform.shear(plane: FrameLike, direction: Point3, factor: float) -> Transform
```
Every point slid along `direction` by `factor` times its height above `plane`. `direction` is normalised, so `factor` alone sets the slide; one off the plane raises `BuildError`.

```python
Transform.plane_to_plane(a: FrameLike, b: FrameLike) -> Transform
```
The rigid map sending frame `a` onto frame `b`.

```python
Transform.change_basis(from_: FrameLike, to: FrameLike) -> Transform
```
Coordinates in frame `from_` to coordinates in frame `to`.

```python
Transform.planar_projection(plane: FrameLike) -> Transform
```
The orthogonal projection onto `plane` (singular by design).

```python
Transform.project_along(plane: FrameLike, direction: Point3) -> Transform
```
The parallel projection onto `plane` along `direction`; a direction in the plane raises `BuildError`.

```python
transform.rows: tuple[float, ...]  (property)
```
The 16 numbers, row-major.

```python
transform.point(p: Point3) -> tuple[float, float, float]
```
Where the map takes the point `p`.

```python
transform.inverse() -> Transform
```
The map undoing this one; a singular map raises `BuildError`.

```python
transform.is_rigid(tolerance: float = _MAP_TOLERANCE) -> bool
```
Whether the linear part is orthogonal (`AᵀA = I` to `tolerance`, 1e-9 by default): a rotation or a mirror.

```python
transform.is_similarity(tolerance: float = _MAP_TOLERANCE) -> float | None
```
The scale `k` where the linear part is `k` times an orthogonal one (to `tolerance`, relative to `k²`); `None` otherwise.

```python
transform.decompose_rigid(tolerance: float = _MAP_TOLERANCE) -> tuple[tuple[float, float, float], Transform] | None
```
`(translation, orthogonal part)` for a rigid map; `None` otherwise.

```python
transform.decompose_similarity(tolerance: float = _MAP_TOLERANCE) -> tuple[tuple[float, float, float], Transform, float] | None
```
`(translation, orthogonal part, k)` for a similarity; `None` otherwise.

```python
transform.decompose_affine() -> tuple[tuple[float, float, float], Transform, Transform, tuple[float, float, float]] | None
```
`(translation, rotation, axes, stretch)` with the linear part `rotation · axes · diag(stretch) · axesᵀ`: `rotation` carries the mirror, `axes` is a proper rotation whose columns are the stretch directions, the stretches come largest first. `None` for a singular map, or one stretched past 1e7:1.

### Quaternion

```python
class Quaternion
```

A rotation as `w + xi + yj + zk`. Immutable; it iterates as `w, x, y, z`. `q` and `-q` are the same rotation; a non-unit one is normalised where it becomes a rotation, and a zero one raises `BuildError` there. `a * b` turns by `b`, then by `a`.

```python
Quaternion.from_axis_angle(direction: Point3, radians: float) -> Quaternion
```
The turn of `radians` about `direction`, right-handed.

```python
Quaternion.from_transform(t: 'Transform') -> Quaternion
```
The rotation in `t`'s linear part (its translation ignored); anything but a proper rotation raises `BuildError`.

```python
Quaternion.slerp(a: 'Quaternion', b: 'Quaternion', s: float) -> Quaternion
```
From `a` (`s = 0`) to `b` (`s = 1`) along the shorter arc.

```python
quaternion.to_transform(centre: Point3 = (0.0, 0.0, 0.0)) -> Transform
```
This rotation as a `Transform` fixing `centre`.

```python
quaternion.w: float  (property)
quaternion.x: float  (property)
quaternion.y: float  (property)
quaternion.z: float  (property)
```
The four numbers.

```python
quaternion.length: float  (property)
```
Its length; 1 for a rotation as made here.

```python
quaternion.angle: float  (property)
```
The turn, in `[0, 2π]`.

```python
quaternion.axis: tuple[float, float, float] | None  (property)
```
The turn's axis; `None` for the identity.

```python
quaternion.conjugate() -> Quaternion
```
The opposite turn.

```python
quaternion.normalize() -> Quaternion
```
This quaternion at length 1; a zero one raises `BuildError`.

### Interval

```python
class Interval
```

A parameter range `t0..t1`, in either order: `length` and `swapped` keep the order, the set operations (`grown`, `union`, `intersect`) answer increasing. Immutable and hashable; it iterates as `(t0, t1)`, so two numbers go wherever an `Interval` does. The values' angle and height ranges and the surfaces' domains are intervals.

```python
Interval.of(value: 'Interval | Iterable[float]') -> Interval
```
An `Interval`, or two numbers, as an `Interval`; any other count raises `BuildError`.

```python
interval.t0: float  (property)
interval.t1: float  (property)
```
The two ends, as given.

```python
interval.length: float  (property)
```
`t1 - t0`: negative for a decreasing interval.

```python
interval.mid: float  (property)
```
The middle, `(t0 + t1) / 2`.

```python
interval.min: float  (property)
interval.max: float  (property)
```
The smaller and the larger end.

```python
interval.is_increasing: bool  (property)
```
Whether `t0 < t1`.

```python
interval.is_singleton: bool  (property)
```
Whether `t0 == t1`.

```python
interval.swap() -> Interval
```
The interval `t1..t0`.

```python
interval.grown(t: float) -> Interval
```
The increasing interval holding this one and `t`.

```python
interval.union(o: 'Interval | Iterable[float]') -> Interval
```
The increasing interval holding this one and `o`.

```python
interval.intersect(o: 'Interval | Iterable[float]') -> Interval | None
```
The increasing overlap with `o`; `None` where the two are apart. Two that touch give a singleton.

```python
interval.contains(t: float) -> bool
```
Whether `t` lies in the closed range, in either order.

```python
interval.parameter_at(s: float) -> float
```
`t0 + s (t1 - t0)`: the fraction `s` of the way from `t0`; outside 0..1 extrapolates.

```python
interval.normalized_parameter_at(t: float) -> float | None
```
The fraction of the way `t` lies from `t0` toward `t1`; `None` for a singleton.

### Units

```python
class Units
```

The units a document's expressions understand — lengths `mm cm m in ft um km yd`, angles `deg rad`, masses `mg g kg t lb oz`, times `ms s min h`, forces `N kN lbf`, pressures `Pa kPa MPa GPa bar psi`, energies `J kJ` and powers `W kW`, with their products, powers and brackets (`mm^2`, `kg/m^3`, `N*m`, `mm/(s*s)`) — as free-standing calls on the same parser `Document.eval()` uses, for a tool that reads, converts or shows a value the way the user typed it. Units are checked by dimension, so `N*m` converts to `J`. The numbers the SDK's other calls take carry no unit of their own; a `Quantity` carries one.

```python
Units.convert(value: float, from_unit: str, to_unit: str) -> float
```
`value` in unit `from` as a number in unit `to`: `convert(1, "in", "mm")` is 25.4. Units of two different quantities (an area and a length, an angle and a length), an unknown unit or a value that is not finite raises `BuildError`, naming both units and their quantities.

```python
Units.evaluate(text: str, unit: str) -> float
```
An expression, `1 in + 3 mm`, as a number in `unit` (28.4 in `mm`). A bare number is read in `unit`, as a document reads it in its own units. An expression of another quantity than `unit`, an unknown name or unit, or one that does not parse raises `BuildError`, in the parser's words.

```python
Units.format(value: float, unit: str, precision: int = 3) -> str
```
`value` in `unit` as text: `format(12.7, "mm", 2)` is `12.70 mm`. `precision` digits after the point; a negative `precision` gives the shortest text that reads back to the same number. An unknown unit raises `BuildError`.

```python
Units.list() -> list[dict[str, Any]]
```
Every unit word: rows of `name`, `quantity` (`length`, `angle`, `mass`, `time`, `force`, `pressure`, `energy`, `power`) and `si`, the factor to its quantity's SI unit, `mm` first and the seven lengths and angles of earlier releases before the rest.

```python
Units.simplify(unit: str) -> str
```
`unit` written plainly: each word once with its total power, the raised ones first, then `/` each lowered one (`mm*mm/s` is `mm^2/s`, `(N*m)/(N)` is `m`), `1` where nothing is left. The words are kept, not converted. A unit that does not read raises `BuildError`.

```python
Units.parse(text: str) -> Quantity
```
A `Quantity` read from `text`: a number then a unit (`12.5 mm`, `3 N*m/m`) keeps that unit, simplified (3 `N`); any other expression with no names (`1 in + 3 mm`) comes back in its dimension's base unit, `mm`, `rad`, `kg` and `s` to their powers (28.4 `mm`); a bare number has the unit `1` (FeatureScript's `evaluateExpression`). Text that does not parse or names a parameter raises `BuildError`.

### Quantity

```python
class Quantity
```

A number with its unit (FeatureScript's `ValueWithUnits`), from `Units.parse()` or built from a value and a unit text. Where the language has operators (Python, C#) a sum or a difference is in the left operand's unit with the right one converted, two dimensions refused; a product or a quotient multiplies or divides the units (`10 N` times `2 m` is `20 N*m`); a plain number scales.

```python
quantity.value  (attribute)
```
The number, in `Quantity.unit`.

```python
quantity.unit  (attribute)
```
The unit text, simplified as `Units.simplify()` writes it.

```python
quantity.to(unit: str) -> Quantity
```
This quantity in `unit`. A unit of another dimension raises `BuildError`.

```python
quantity.in_unit(unit: str) -> float
```
The number this quantity is in `unit`. A unit of another dimension raises `BuildError`.

```python
quantity.close_to(other: 'Quantity', tolerance: float = 1e-09) -> bool
```
Whether `other`, converted to this unit, is within `tolerance` of this value (FeatureScript's `tolerantEquals`).

```python
quantity.format(precision: int = -1) -> str
```
`12.50 mm`: `Units.format()` with this value and unit.

### Tolerances

```python
class Tolerances(NamedTuple)
```

What a solid declares about its own precision, as a named tuple: `absolute`, a length in the model's own units, and `angular`, in radians — each none where nothing declared it. What `Solid.tolerances` returns.

### CurveFoot

```python
class CurveFoot(NamedTuple)
```

The closest point of a curve value, as a named tuple: its parameter `t`, the `point`, and `unique` — `False` where several points lie equally near and `point` is a fixed pick among them (a point on a circle's axis, one equidistant from an arc's ends).

### SurfaceFoot

```python
class SurfaceFoot(NamedTuple)
```

The closest point of a surface value, as a named tuple: its parameters `u`, `v`, the `point`, and `unique` — `False` where several points lie equally near and `point` is a fixed pick among them (a sphere's centre, a point on an axis).

### Line

```python
class Line(_CurveValue)
```

The segment from `start` to `end`, as a value: a piece of construction geometry to measure, to project onto and to map, without building a solid. Its parameter runs 0..1. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
line.start: tuple[float, float, float]  (property)
line.end: tuple[float, float, float]  (property)
```
The two ends.

```python
line.point_at(t: float) -> tuple[float, float, float]
```
The point at `t`: the fraction `t` of the way from `start` to `end` (0..1 spans the segment).

```python
line.tangent_at(t: float) -> tuple[float, float, float]
```
The unit tangent at `t`, the way `t` grows.

```python
line.length() -> float
```
The length.

```python
line.closest_point(p: Point3) -> CurveFoot
```
The `CurveFoot` nearest `p`: its parameter `t`, the `point` and `unique`. Exact for every kind, in closed form rather than by iteration. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a point on a circle's axis, one equidistant from an arc's two ends; `True` otherwise.

```python
line.distance_to(p: Point3) -> float
```
How far `p` lies from the curve: the distance to its `closest_point`.

```python
line.to_nurbs() -> NurbsCurve
```
The curve as its exact `NurbsCurve` (a conic as a rational quadratic).

```python
line.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
line.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Circle

```python
class Circle(_ConicValue)
```

The circle of `radius` about the frame's origin in its x-y plane, running counter-clockwise about its z from its x, as a value. `Curve`'s `value` gives an edge's circle. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
Circle.through(a: Point3, b: Point3, c: Point3) -> Circle
```
The circle through the points `a`, `b` and `c`: its x toward `a`, turning `a`, `b`, `c` counter-clockwise. Three points on one line raises `BuildError`.

```python
circle.radius: float  (property)
```
The radius.

```python
circle.point_at(t: float) -> tuple[float, float, float]
```
The point at `t`: `t` the angle in radians from the frame's x toward its y.

```python
circle.tangent_at(t: float) -> tuple[float, float, float]
```
The unit tangent at `t`, the way `t` grows.

```python
circle.length() -> float
```
The length.

```python
circle.closest_point(p: Point3) -> CurveFoot
```
The `CurveFoot` nearest `p`: its parameter `t`, the `point` and `unique`. Exact for every kind, in closed form rather than by iteration. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a point on a circle's axis, one equidistant from an arc's two ends; `True` otherwise.

```python
circle.distance_to(p: Point3) -> float
```
How far `p` lies from the curve: the distance to its `closest_point`.

```python
circle.to_nurbs() -> NurbsCurve
```
The curve as its exact `NurbsCurve` (a conic as a rational quadratic).

```python
circle.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
circle.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
circle.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Arc

```python
class Arc(_ConicValue)
```

The part of a circle over `angle` (an `Interval` or two numbers, increasing, by at most a full turn), as a value: the circle's frame and radius, its angles measured from the frame's x toward its y. `Curve`'s `value` gives an edge's arc. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
Arc.through(a: Point3, b: Point3, c: Point3) -> Arc
```
The arc from `a` through `b` to `c`. Three points on one line raises `BuildError`.

```python
Arc.from_start_tangent_end(a: Point3, tangent: Point3, c: Point3) -> Arc
```
The arc leaving `a` along `tangent` and ending at `c`. A zero tangent, or a `c` on the tangent's line, raises `BuildError`.

```python
arc.radius: float  (property)
```
The radius.

```python
arc.angle: Interval  (property)
```
The angle range, an `Interval`.

```python
arc.start: tuple[float, float, float]  (property)
arc.end: tuple[float, float, float]  (property)
arc.mid: tuple[float, float, float]  (property)
```
The points at the start, the end and halfway along.

```python
arc.point_at(t: float) -> tuple[float, float, float]
```
The point at `t`: `t` the angle in radians from the frame's x toward its y.

```python
arc.tangent_at(t: float) -> tuple[float, float, float]
```
The unit tangent at `t`, the way `t` grows.

```python
arc.length() -> float
```
The length.

```python
arc.closest_point(p: Point3) -> CurveFoot
```
The `CurveFoot` nearest `p`: its parameter `t`, the `point` and `unique`. Exact for every kind, in closed form rather than by iteration. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a point on a circle's axis, one equidistant from an arc's two ends; `True` otherwise.

```python
arc.distance_to(p: Point3) -> float
```
How far `p` lies from the curve: the distance to its `closest_point`.

```python
arc.to_nurbs() -> NurbsCurve
```
The curve as its exact `NurbsCurve` (a conic as a rational quadratic).

```python
arc.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
arc.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
arc.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Ellipse

```python
class Ellipse(_ConicValue)
```

The ellipse of radius `r1` along the frame's x and `r2` along its y, as a value. Unlike a circle it takes any affine map that keeps it an ellipse. `Curve`'s `value` gives an edge's whole ellipse (an elliptical arc's range stays on the `Curve`). Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
Ellipse.from_circle(circle: Circle) -> Ellipse
```
`circle` as an ellipse of two equal radii, to map by a non-uniform scale or a shear.

```python
ellipse.r1: float  (property)
ellipse.r2: float  (property)
```
The radii along the frame's x and y.

```python
ellipse.point_at(t: float) -> tuple[float, float, float]
```
The point at `t`: `t` the eccentric angle in radians, from the frame's x toward its y.

```python
ellipse.tangent_at(t: float) -> tuple[float, float, float]
```
The unit tangent at `t`, the way `t` grows.

```python
ellipse.length() -> float
```
The perimeter, in closed form.

```python
ellipse.closest_point(p: Point3) -> CurveFoot
```
The `CurveFoot` nearest `p`: its parameter `t`, the `point` and `unique`. Exact for every kind, in closed form rather than by iteration. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a point on a circle's axis, one equidistant from an arc's two ends; `True` otherwise.

```python
ellipse.distance_to(p: Point3) -> float
```
How far `p` lies from the curve: the distance to its `closest_point`.

```python
ellipse.to_nurbs() -> NurbsCurve
```
The curve as its exact `NurbsCurve` (a conic as a rational quadratic).

```python
ellipse.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
ellipse.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
ellipse.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Sphere

```python
class Sphere(_SurfaceValue)
```

The sphere of `radius` about the frame's origin, as a value: `u` the longitude from the frame's x, `v` the latitude toward its z. Measure it, project onto it, test points against it, or make it a solid with `to_solid`. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
sphere.radius: float  (property)
```
The radius.

```python
sphere.point_at(u: float, v: float) -> tuple[float, float, float]
```
The point at `(u, v)`, in the ranges `domain` gives.

```python
sphere.normal_at(u: float, v: float) -> tuple[float, float, float]
```
The outward unit normal at `(u, v)`.

```python
sphere.closest_point(p: Point3) -> SurfaceFoot
```
The `SurfaceFoot` nearest `p` on the surface (a cylinder's and a cone's side, not their caps): its `u`, `v`, the `point` and `unique`. Exact for every kind, in closed form. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a sphere's centre, a point on a cylinder's, cone's or torus's axis; `True` otherwise.

```python
sphere.distance_to(p: Point3) -> float
```
How far `p` lies from the surface: the distance to its `closest_point`.

```python
sphere.domain() -> tuple[Interval, Interval]
```
The `u` and `v` ranges, as two `Interval`s.

```python
sphere.to_nurbs_sheet() -> Solid
```
The surface alone, as an open sheet on its exact NURBS form.

```python
sphere.contains(p: Point3, tolerance: float = 1e-09) -> bool
```
Whether `p` lies inside the closed shape or within `tolerance` of it (1e-9 by default).

```python
sphere.area() -> float
```
The boundary's area, in closed form: a cylinder's and a cone's caps included.

```python
sphere.volume() -> float
```
The volume enclosed, in closed form.

```python
sphere.to_solid() -> Solid
```
The shape as a closed exact B-rep `Solid`, to join, cut and write.

```python
sphere.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
sphere.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
sphere.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Cylinder

```python
class Cylinder(_SurfaceValue)
```

The capped cylinder of `radius` about the frame's z over `height` (an increasing `Interval` along z, or two numbers), as a value: `u` the angle from the frame's x, `v` the height. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
cylinder.radius: float  (property)
```
The radius.

```python
cylinder.height: Interval  (property)
```
The range along the frame's z, an `Interval`.

```python
cylinder.point_at(u: float, v: float) -> tuple[float, float, float]
```
The point at `(u, v)`, in the ranges `domain` gives.

```python
cylinder.normal_at(u: float, v: float) -> tuple[float, float, float]
```
The outward unit normal at `(u, v)`.

```python
cylinder.closest_point(p: Point3) -> SurfaceFoot
```
The `SurfaceFoot` nearest `p` on the surface (a cylinder's and a cone's side, not their caps): its `u`, `v`, the `point` and `unique`. Exact for every kind, in closed form. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a sphere's centre, a point on a cylinder's, cone's or torus's axis; `True` otherwise.

```python
cylinder.distance_to(p: Point3) -> float
```
How far `p` lies from the surface: the distance to its `closest_point`.

```python
cylinder.domain() -> tuple[Interval, Interval]
```
The `u` and `v` ranges, as two `Interval`s.

```python
cylinder.to_nurbs_sheet() -> Solid
```
The surface alone, as an open sheet on its exact NURBS form.

```python
cylinder.contains(p: Point3, tolerance: float = 1e-09) -> bool
```
Whether `p` lies inside the closed shape or within `tolerance` of it (1e-9 by default).

```python
cylinder.area() -> float
```
The boundary's area, in closed form: a cylinder's and a cone's caps included.

```python
cylinder.volume() -> float
```
The volume enclosed, in closed form.

```python
cylinder.to_solid() -> Solid
```
The shape as a closed exact B-rep `Solid`, to join, cut and write.

```python
cylinder.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
cylinder.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
cylinder.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Cone

```python
class Cone(_SurfaceValue)
```

The capped cone of base `radius` on the frame's x-y plane, its apex `height` up its z, as a value: `u` the angle from the frame's x, `v` the height. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
cone.radius: float  (property)
```
The base radius.

```python
cone.height: float  (property)
```
How far up the frame's z the apex lies.

```python
cone.point_at(u: float, v: float) -> tuple[float, float, float]
```
The point at `(u, v)`, in the ranges `domain` gives.

```python
cone.normal_at(u: float, v: float) -> tuple[float, float, float]
```
The outward unit normal at `(u, v)`.

```python
cone.closest_point(p: Point3) -> SurfaceFoot
```
The `SurfaceFoot` nearest `p` on the surface (a cylinder's and a cone's side, not their caps): its `u`, `v`, the `point` and `unique`. Exact for every kind, in closed form. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a sphere's centre, a point on a cylinder's, cone's or torus's axis; `True` otherwise.

```python
cone.distance_to(p: Point3) -> float
```
How far `p` lies from the surface: the distance to its `closest_point`.

```python
cone.domain() -> tuple[Interval, Interval]
```
The `u` and `v` ranges, as two `Interval`s.

```python
cone.to_nurbs_sheet() -> Solid
```
The surface alone, as an open sheet on its exact NURBS form.

```python
cone.contains(p: Point3, tolerance: float = 1e-09) -> bool
```
Whether `p` lies inside the closed shape or within `tolerance` of it (1e-9 by default).

```python
cone.area() -> float
```
The boundary's area, in closed form: a cylinder's and a cone's caps included.

```python
cone.volume() -> float
```
The volume enclosed, in closed form.

```python
cone.to_solid() -> Solid
```
The shape as a closed exact B-rep `Solid`, to join, cut and write.

```python
cone.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
cone.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
cone.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Torus

```python
class Torus(_SurfaceValue)
```

The torus of `major` radius about the frame's z and `minor` radius about that circle, as a value: `u` the angle about the z from the frame's x, `v` the angle about the tube. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
torus.major: float  (property)
torus.minor: float  (property)
```
The radius of the tube's centre circle, and the tube's own.

```python
torus.point_at(u: float, v: float) -> tuple[float, float, float]
```
The point at `(u, v)`, in the ranges `domain` gives.

```python
torus.normal_at(u: float, v: float) -> tuple[float, float, float]
```
The outward unit normal at `(u, v)`.

```python
torus.closest_point(p: Point3) -> SurfaceFoot
```
The `SurfaceFoot` nearest `p` on the surface (a cylinder's and a cone's side, not their caps): its `u`, `v`, the `point` and `unique`. Exact for every kind, in closed form. `unique` is `False` where several points lie equally near and the answer is a fixed pick among them — a sphere's centre, a point on a cylinder's, cone's or torus's axis; `True` otherwise.

```python
torus.distance_to(p: Point3) -> float
```
How far `p` lies from the surface: the distance to its `closest_point`.

```python
torus.domain() -> tuple[Interval, Interval]
```
The `u` and `v` ranges, as two `Interval`s.

```python
torus.to_nurbs_sheet() -> Solid
```
The surface alone, as an open sheet on its exact NURBS form.

```python
torus.contains(p: Point3, tolerance: float = 1e-09) -> bool
```
Whether `p` lies inside the closed shape or within `tolerance` of it (1e-9 by default).

```python
torus.area() -> float
```
The boundary's area, in closed form: a cylinder's and a cone's caps included.

```python
torus.volume() -> float
```
The volume enclosed, in closed form.

```python
torus.to_solid() -> Solid
```
The shape as a closed exact B-rep `Solid`, to join, cut and write.

```python
torus.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
torus.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
torus.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Cuboid

```python
class Cuboid(_SolidValue)
```

The box over `x`, `y`, `z` (increasing `Interval`s, or pairs) along its frame's axes, as a value: an oriented bounding box, a region to test points against, a block to make a solid of. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
Cuboid.from_bounds(min: Point3, max: Point3) -> Cuboid
```
The world-aligned box from `min` to `max`; an empty or flat one raises `BuildError`.

```python
Cuboid.around(frame: FrameLike, points: 'Iterable[Point3]') -> Cuboid
```
The tightest box holding `points`, aligned to `frame`. No points, or points flat along one of the frame's axes (a sheet, not a box), raises `BuildError`.

```python
cuboid.x: Interval  (property)
cuboid.y: Interval  (property)
cuboid.z: Interval  (property)
```
The three ranges along the frame's axes, as `Interval`s.

```python
cuboid.corners() -> list[tuple[float, float, float]]
```
The eight corners: the `z0` face counter-clockwise about the frame's z from `(x0, y0)`, then the `z1` face in the same order.

```python
cuboid.point_at(sx: float, sy: float, sz: float) -> tuple[float, float, float]
```
The point the fractions `sx`, `sy`, `sz` of the way along each range.

```python
cuboid.closest_point(p: Point3) -> tuple[float, float, float]
```
The closest point of the solid box to `p`: `p` itself where it lies inside.

```python
cuboid.contains(p: Point3, tolerance: float = 1e-09) -> bool
```
Whether `p` lies inside the closed shape or within `tolerance` of it (1e-9 by default).

```python
cuboid.area() -> float
```
The boundary's area, in closed form: a cylinder's and a cone's caps included.

```python
cuboid.volume() -> float
```
The volume enclosed, in closed form.

```python
cuboid.to_solid() -> Solid
```
The shape as a closed exact B-rep `Solid`, to join, cut and write.

```python
cuboid.frame: Frame  (property)
```
The `Frame` the value is placed on.

```python
cuboid.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The exact world box, `(min, max)`, from the closed form rather than from samples.

```python
cuboid.transform(t: 'Transform | Sequence[float]')
```
This value under `t` (a `Transform`, or 16 numbers), a value of the same type. A line takes any map that keeps its ends apart and an ellipse any that keeps it an ellipse; every other value only a similarity — turn a circle into an `Ellipse` first for anything else. Any other map raises `BuildError`.

### Rectangle

```python
class Rectangle(_CurveValue)
```

The rectangle over `x` and `y` (increasing `Interval`s, or pairs) in its frame's x-y plane, as a value — Rhino's `Rectangle3d`. As a curve it is its boundary: `t` runs 0..4, one unit a side, from corner `(x0, y0)` counter-clockwise about the frame's z. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
rectangle.x: Interval  (property)
rectangle.y: Interval  (property)
```
The two ranges along the frame's x and y, as `Interval`s.

```python
rectangle.frame: Frame  (property)
```
The `Frame` the rectangle lies on.

```python
rectangle.corners() -> list[tuple[float, float, float]]
```
The four corners in Rhino's `Corner(i)` order: `(x0, y0)`, `(x1, y0)`, `(x1, y1)`, `(x0, y1)`.

```python
rectangle.area() -> float
```
The filled rectangle's area.

```python
rectangle.point_at(t: float) -> tuple[float, float, float]
```
The boundary's point at `t`: side `k` for `t` in `k..k+1`. A `t` outside 0..4 is clamped, as Rhino's `PointAt` does, not wrapped.

```python
rectangle.tangent_at(t: float) -> tuple[float, float, float]
```
The unit direction of `t`'s side: the frame's x, y, -x, -y in turn.

```python
rectangle.length() -> float
```
The boundary's length, the circumference.

```python
rectangle.closest_point(p: Point3) -> CurveFoot
```
The `CurveFoot` on the boundary nearest `p` (projected onto the plane first). `unique` is `False` where two sides lie equally near — the centre, any point on the medial axis — and the answer is a fixed pick among them.

```python
rectangle.distance_to(p: Point3) -> float
```
How far `p` lies from the boundary.

```python
rectangle.closest_point_in(p: Point3, include_interior: bool = True) -> tuple[float, float, float]
```
Rhino's `ClosestPoint(p, includeInterior)`: `p` projected onto the plane and clamped into the filled rectangle when `include_interior` (the default), else the boundary's closest point.

```python
rectangle.contains(p: Point3, tolerance: 'float | None' = None) -> str
```
Where `p`, projected onto the plane, lies: `"inside"`, `"outside"`, or `"on"` within `tolerance` of the boundary (Rhino's `Contains`). `tolerance` None (or NaN) is unset — the rectangle's own effective tolerance, `tolerance.relative` times its diagonal; 0 is exact, so only a point exactly on the boundary is on it. A negative or infinite one raises `BuildError`.

```python
rectangle.to_sheet() -> Solid
```
The filled rectangle as a one-face planar sheet `Solid`, facing the frame's z.

```python
rectangle.to_nurbs() -> NurbsCurve
```
The boundary as its exact closed degree-1 `NurbsCurve`, a knot at each corner, so its parameter is `t`.

```python
rectangle.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The world box of the four corners, `(min, max)`.

```python
rectangle.transform(t: 'Transform | Sequence[float]')
```
This rectangle under `t` (a `Transform`, or 16 numbers): any map that keeps its sides square — a similarity, a mirror, a stretch along its own axes. A shear in its plane, or a map that flattens it, raises `BuildError` (Rhino's `Transform` answers a rectangle that is not the image).

### Triangle

```python
class Triangle(_Value)
```

The triangle `a`, `b`, `c`, as a value — Rhino's `Triangle3d`. Collinear or coincident points (an area at most 1e-12 of the longest side squared) raises `BuildError`. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
triangle.a: tuple[float, float, float]  (property)
triangle.b: tuple[float, float, float]  (property)
triangle.c: tuple[float, float, float]  (property)
```
The three vertices.

```python
triangle.area() -> float
```
The area.

```python
triangle.perimeter() -> float
```
The sum of the three sides.

```python
triangle.centroid() -> tuple[float, float, float]
```
The area centroid, the vertices' mean (Rhino's `AreaCenter`).

```python
triangle.circumcircle() -> Circle
```
The `Circle` through `a`, `b` and `c`: its x toward `a`, turning them counter-clockwise.

```python
triangle.point_at(wa: float, wb: float, wc: float) -> tuple[float, float, float]
```
The point of barycentric weights `wa`, `wb`, `wc`, used as given (they need not sum to 1).

```python
triangle.barycentric(p: Point3) -> tuple[float, float, float]
```
The weights `(wa, wb, wc)`, summing to 1, of `p` projected onto the triangle's plane.

```python
triangle.closest_point(p: Point3) -> tuple[float, float, float]
```
The closest point of the filled triangle to `p`, exact (by the vertex, edge and face regions, no iteration).

```python
triangle.distance_to(p: Point3) -> float
```
How far `p` lies from the filled triangle.

```python
triangle.edge(i: int) -> Line
```
Edge `i` as a `Line`: 0 `a` to `b`, 1 `b` to `c`, 2 `c` to `a`. Any other `i` raises `BuildError`.

```python
triangle.to_sheet() -> Solid
```
The filled triangle as a one-face planar sheet `Solid`, its normal turning `a`, `b`, `c` counter-clockwise.

```python
triangle.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The world box of the three vertices, `(min, max)`.

```python
triangle.transform(t: 'Transform | Sequence[float]')
```
This triangle under `t` (a `Transform`, or 16 numbers): any affine map, the vertices to their images. One that flattens it raises `BuildError`.

### Ray

```python
class Ray(_Value)
```

The half-line from `position` along `direction`, as a value — Rhino's `Ray3d`. The direction is kept as given, not unitised, so `t` counts lengths of it; a zero one raises `BuildError`. Shooting a ray at a solid is not here: see `Solid.hits()`. Immutable, with nothing to free: equal by value, hashable, iterating as its numbers, the maths the library's own, so every language answers alike. A frame argument is a `Frame` or 12 numbers; one within 1e-6 of right-handed and orthonormal is squared up, any other raises `BuildError`, as does a size that is not positive and finite.

```python
ray.position: tuple[float, float, float]  (property)
ray.direction: tuple[float, float, float]  (property)
```
The start and the direction.

```python
ray.point_at(t: float) -> tuple[float, float, float]
```
`position + t * direction`, for any `t` — behind the start too, as Rhino's `PointAt`.

```python
ray.closest_point(p: Point3) -> CurveFoot
```
The `CurveFoot` on the ray nearest `p`: `t` clamped at 0, so a point behind the start answers the start. Always `unique`.

```python
ray.distance_to(p: Point3) -> float
```
How far `p` lies from the ray.

```python
ray.bounds() -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
A ray has no box: this raises `BuildError`.

```python
ray.transform(t: 'Transform | Sequence[float]')
```
This ray under `t` (a `Transform`, or 16 numbers): any affine map, the position as a point and the direction as a vector. One that kills the direction raises `BuildError`.

### Query

```python
class Query(_Steps)
```

Faces, edges and vertices picked by data. A query is a rule, not a list of ids: it starts from every face, edge or vertex of a solid, and each step narrows the set, left to right. The roots are `Query.faces()`, `Query.edges()` and `Query.vertices()`; a solid's own `Solid.faces()`, `Solid.edges()` and `Solid.vertices()` are bound to it, so the terminals need no argument. A bound query handed to another solid's verb is resolved on that verb's solid.

`s.faces().planar().facing(Z).one()` is the top of a box, and `s.edges().of(s.faces().planar().facing(Z).max(Z)).convex().all()` the convex edges around it. Every verb that takes face or edge ids takes a query where it takes ids, and resolves it on its own solid: `s.face_frame(s.faces().planar().facing(Z).one())`.

A query is also plain data. `Query.to_json()` writes it as `{"faces": [{"kind": "plane"}, {"facing": {"dir": [0, 0, 1]}}]}` — the root key names the kind, each step is a one-key object — and `Query.from_json()` reads one back, so a query can be saved with a file, sent over a wire or written by hand. An unknown key, a step that does not apply to the kind, or a malformed value is refused before anything runs, naming the step's path: `query: faces[2].facing: "dir" must be 3 numbers`. An empty step list is everything.

Ids are what the kernel's own tables use: a face is its index in the solid's face list, an edge its row in the edge table (`Solid.edge_rows`), a vertex its row in the vertex table, and `all()` answers them ascending. An angle is in radians and, left out, is the angle the solid declares (else 1 degree). `radius`, `area` and `length` compare with `eq` (and `tol`), or with `lo` and `hi`, either optional.

Ranking steps are steps like any other, so the order reads left to right: `faces().planar().max(Z)` is the highest planar face, `faces().max(Z).planar()` the highest faces that happen to be planar. Ties are kept; `one()` is what fails loudly on one.

#### Roots

```python
Query.faces() -> Query
```
Every face, as a query. On the class it is unbound, and its terminals take the solid (`Query.faces().planar().all(solid)`); `Solid.faces()` is the same query bound to a solid.

```python
Query.edges() -> Query
```
Every edge, as a query; edges are the rows of `Solid.edge_rows`. `Solid.edges()` is bound to a solid.

```python
Query.vertices() -> Query
```
Every vertex, as a query. `Solid.vertices()` is bound to a solid.

```python
query.to_json() -> str
```
The query as JSON text, the form above.

```python
Query.from_json(text: 'str | dict') -> Query
```
A query from its JSON text, or from the parsed value. A malformed one is refused with the path of the step at fault.

#### Terminals

```python
query.all(solid: 'Solid | None' = None) -> list[int]
```
Every id the query keeps, ascending; none if it keeps none. Never fails on a valid query.

```python
query.one(solid: 'Solid | None' = None) -> int
```
The single id. No match fails (`query: matched no faces`), and so do several (`query: matched 3 faces: 4, 7, 9`): the message lists them.

```python
query.first(solid: 'Solid | None' = None) -> int
```
The lowest id; no match fails. Deterministic, but it does not survive a change of topology.

#### Filters

```python
query.kind(*words)
filter.kind(*words)
kind(*words) -> Filter
```
Faces whose surface kind, or edges whose curve kind, is one of `words`. Faces: `plane`, `cylinder`, `cone`, `sphere`, `torus`, `nurbs`, `revolution`, `extrusion`, `sum`. Edges: `line`, `circle`, `ellipse`, `parabola`, `hyperbola`, `nurbs` — the words `Solid.face_kind()` and `Solid.edge_rows` report.

```python
query.planar()
filter.planar()
planar() -> Filter
```
Planes: `kind("plane")`.

```python
query.cylindrical()
filter.cylindrical()
cylindrical() -> Filter
```
Cylinders: `kind("cylinder")`.

```python
query.conical()
filter.conical()
conical() -> Filter
```
Cones: `kind("cone")`.

```python
query.spherical()
filter.spherical()
spherical() -> Filter
```
Spheres: `kind("sphere")`.

```python
query.toroidal()
filter.toroidal()
toroidal() -> Filter
```
Tori: `kind("torus")`.

```python
query.linear()
filter.linear()
linear() -> Filter
```
Straight edges: `kind("line")`.

```python
query.circular()
filter.circular()
circular() -> Filter
```
Circle edges: `kind("circle")`.

```python
query.radius(eq=None, *, lo=None, hi=None, tol=None)
filter.radius(eq=None, *, lo=None, hi=None, tol=None)
radius(eq=None, *, lo=None, hi=None, tol=None) -> Filter
```
Cylinders and spheres by their radius, circles (and arcs of them) by theirs; every other kind is dropped. `eq` with an optional `tol` (default `1e-6 * max(1, |eq|)`), or `lo` and `hi`, inclusive and either optional. A negative `tol`, or `lo` above `hi`, is refused.

```python
query.area(eq=None, *, lo=None, hi=None, tol=None)
filter.area(eq=None, *, lo=None, hi=None, tol=None)
area(eq=None, *, lo=None, hi=None, tol=None) -> Filter
```
Faces by exact area, compared as `Query.radius()` is.

```python
query.length(eq=None, *, lo=None, hi=None, tol=None)
filter.length(eq=None, *, lo=None, hi=None, tol=None)
length(eq=None, *, lo=None, hi=None, tol=None) -> Filter
```
Edges by exact length, compared as `Query.radius()` is.

```python
query.facing(dir, angle=None)
filter.facing(dir, angle=None)
facing(dir, angle=None) -> Filter
```
**Planar** faces whose outward normal lies within `angle` of `dir`. `facing(Z)` is the tops only; a curved face has no single normal and is never kept — pick those with `Query.parallel()`, `Query.perpendicular()` or `Query.max()`.

```python
query.parallel(dir, angle=None)
filter.parallel(dir, angle=None)
parallel(dir, angle=None) -> Filter
```
Entities parallel to `dir` in the geometric sense: a line edge along it, a circle or an ellipse whose plane's normal is perpendicular to it, a plane face whose normal is perpendicular to it, a cylinder, cone, torus or revolution whose axis is along it, an extrusion swept along it. Spheres and NURBS are never kept. `faces().parallel(Z)` is the vertical walls, planes and cylinders both.

```python
query.perpendicular(dir, angle=None)
filter.perpendicular(dir, angle=None)
perpendicular(dir, angle=None) -> Filter
```
The same, perpendicular to `dir`: `faces().perpendicular(Z)` is the horizontal planes, tops and bottoms alike, where `Query.facing()` is signed.

```python
query.convex(angle=None)
filter.convex(angle=None)
convex(angle=None) -> Filter
```
Edges whose faces meet convex all along (the kind `Solid.edges_convexity()` reports), within `angle`.

```python
query.concave(angle=None)
filter.concave(angle=None)
concave(angle=None) -> Filter
```
Edges whose faces meet concave all along.

```python
query.smooth(angle=None)
filter.smooth(angle=None)
smooth(angle=None) -> Filter
```
Edges whose faces meet smoothly, within `angle`.

#### Relations

```python
query.of(q: 'Query')
filter.of(q: 'Query')
```
The entities incident to any the sub-query `q` gives — of another kind: the edges bounding some faces, the faces meeting on some edges, the vertices on some edges, and so on through every pair of kinds.

```python
query.adjacent(q: 'Query')
filter.adjacent(q: 'Query')
```
The entities that share a boundary with one the same-kind sub-query `q` gives, and are not in it: faces sharing an edge, edges sharing a vertex. It never includes the sub-query's own; `or` it with the sub-query for both.

```python
query.between(q1: 'Query', q2: 'Query')
filter.between(q1: 'Query', q2: 'Query')
```
Edges with one face in the first face query and another in the second.

```python
query.shell(which: 'str | int')
filter.shell(which: 'str | int')
shell(which: 'str | int') -> Filter
```
Entities on a shell: of kind `"outer"`, `"void"` or `"open"` (the words `Solid.shells` reports), or shell number `n`. Applies to faces, edges and vertices. `faces().shell("void")` is the walls of every cavity; a bad word raises `BuildError`.

```python
query.outer_loop(q: 'Query')
filter.outer_loop(q: 'Query')
outer_loop(q: 'Query') -> Filter
```
Edges, or vertices, on the outer loop of some face the faces query `q` gives. `q` must be a query of faces. Loops are as `Solid.face_loops()` reads them.

```python
query.inner_loops(q: 'Query')
filter.inner_loops(q: 'Query')
inner_loops(q: 'Query') -> Filter
```
Edges, or vertices, on a hole loop of some face `q` gives: `s.edges().inner_loops(s.faces().planar().max(Z))` is the rims of the holes in the top. A loop kind only means something against given faces, so `q` is required, and must be a query of faces.

```python
query.cap(which: str)
filter.cap(which: str)
cap(which: str) -> Filter
```
Faces on the cap plane of the extrusion or partial revolution that built the solid: `"start"`, `"end"` or `"any"` (the caps `Solid.face_flags()` reports). Booleans do not carry the record, so the caps of an extrusion cut into another solid are not known afterwards.

```python
query.ref(r)
filter.ref(r)
```
The one entity a recorded reference finds, none if nothing is found; the reference must be of the root's kind.

#### Places

```python
query.within(to, radius: float)
filter.within(to, radius: float)
within(to, radius: float) -> Filter
```
Entities within `radius` of the point `to`, by exact distance: a face's nearest point to it, an edge's, a vertex itself. Distances are measured with a millionth of the solid's bounding-box diagonal to spare. A negative radius raises `BuildError`.

```python
query.contains_point(point)
filter.contains_point(point)
contains_point(point) -> Filter
```
The entities through point `p`: `Query.within()` at radius 0.

```python
query.intersects_line(origin, dir, tol=None)
filter.intersects_line(origin, dir, tol=None)
intersects_line(origin, dir, tol=None) -> Filter
```
Entities the infinite line through `origin` along `dir` crosses or touches, within `tol` (left out, a millionth of the solid's bounding-box diagonal). A zero `dir` raises `BuildError`.

```python
query.intersects_plane(origin, normal, tol=None)
filter.intersects_plane(origin, normal, tol=None)
intersects_plane(origin, normal, tol=None) -> Filter
```
Entities the plane through `origin` square to `normal` crosses or touches: some of the entity reaches the plane, within `tol` (left out, a millionth of the solid's bounding-box diagonal). A zero `normal` raises `BuildError`.

```python
query.on_plane(origin, normal, tol=None)
filter.on_plane(origin, normal, tol=None)
on_plane(origin, normal, tol=None) -> Filter
```
Entities lying in that plane, all of them within `tol` of it: `faces().on_plane(o, Z)` is the planar faces in the plane through `o`, `edges().on_plane(o, Z)` the edges drawn in it.

```python
query.in_front_of(origin, normal, tol=None)
filter.in_front_of(origin, normal, tol=None)
in_front_of(origin, normal, tol=None) -> Filter
```
Entities wholly on the side of that plane its normal points to; touching the plane, within `tol`, is allowed.

```python
query.on_axis(origin, dir, tol=None)
filter.on_axis(origin, dir, tol=None)
on_axis(origin, dir, tol=None) -> Filter
```
Entities coaxial with the line through `origin` along `dir`, within `tol`: cylinders, cones, tori and revolutions about it and spheres centred on it; circle edges round it; vertices on it. Every other kind is dropped. A zero `dir` raises `BuildError`.

```python
query.matching(q: 'Query')
filter.matching(q: 'Query')
matching(q: 'Query') -> Filter
```
Entities on the same geometry as one the same-kind sub-query `q` gives: faces on the same surface, edges on the same curve, vertices at the same point — the sub-query's own included. `faces().matching(s.faces().planar().max(Z))` is every face on the plane of the top, split or not.

#### Attributes

```python
query.has_attribute(key: str, value=None)
filter.has_attribute(key: str, value=None)
has_attribute(key: str, value=None) -> Filter
```
Entities holding an attribute under `key` — face, edge and vertex attributes, as `Solid.with_face_attribute()`, `Solid.with_edge_attribute()` and `Solid.with_vertex_attribute()` set them — whatever its value. Given a `value` (text, a number, a point or a vector, or an `AttributeValue`), only those whose value equals it: text exactly, numbers within `1e-9` of the larger of 1 and their size, a point and a vector alike by their coordinates.

```python
query.has_attribute_matching(key: str, pattern: str)
filter.has_attribute_matching(key: str, pattern: str)
has_attribute_matching(key: str, pattern: str) -> Filter
```
Entities whose attribute `key` has a text form matching the glob `pattern`: `*` any run of characters (none too), `?` any one character, every other character itself. `edges().has_attribute_matching("role", "weld*")`.

#### Composition

```python
query.not_(f: 'Filter')
filter.not_(f: 'Filter')
```
What the current set holds less what the free filter `f` keeps. The free filters are bare steps with no root yet — `planar()`, `radius(3)` — which is what lets them be passed in.

```python
query.and_(*fs)
filter.and_(*fs)
```
What every one of the free filters keeps, each applied to the current set. Two queries of one root combine as `q1 & q2` where the language has the operator.

```python
query.or_(*fs)
filter.or_(*fs)
```
What any of the free filters keeps. Two queries of one root combine as `q1 | q2` where the language has the operator.

#### Ranking

```python
query.max(dir, tol=None)
filter.max(dir, tol=None)
```
The entities whose centroid lies furthest along `dir` (non-zero, normalised), with every entity within `tol` of the best. A face's centroid is its area centroid, an edge's its length centroid, a vertex's its point. `tol` defaults to a millionth of the solid's bounding-box diagonal.

```python
query.min(dir, tol=None)
filter.min(dir, tol=None)
```
The same, furthest against `dir`.

```python
query.largest(tol=None)
filter.largest(tol=None)
```
The largest face by area or edge by length, with ties within `tol`.

```python
query.smallest(tol=None)
filter.smallest(tol=None)
```
The smallest, with ties within `tol`.

```python
query.nearest(point, tol=None)
filter.nearest(point, tol=None)
```
The entities nearest the point, by exact distance, with ties within `tol`.

#### Directions

```python
```
A direction: three numbers. Anywhere a query takes a direction, any three numbers do. Python, Node and Rust export `X`, `Y` and `Z` as the world's axes, which negate (`-Z`); the other wrappers have their own spelling, below.

```python
```
Bare steps with no root yet: what `Query.not_()`, `Query.and_()` and `Query.or_()` take. The free filters make them — `planar()`, `radius(3)`, `facing(Z)` and the rest of the filter steps above — and the step methods chain on one the way they do on a query. A query converts to its filter where one is wanted.

The free filters are module functions: `cadaclysm_blacksmith.planar()`.

### Solid

```python
class Solid
```

An exact B-rep solid (or an open sheet): planes, cylinders, cones, spheres, tori and NURBS, trimmed and joined, never approximated by triangles. Immutable — every operation returns a new one. Close it when done, or let the language's scope do it; see Lifetimes.

#### Primitives

```python
Solid.cuboid(x: float, y: float, z: float) -> Solid
```
A box `x` × `y` × `z`, centred on the origin.

```python
Solid.cylinder(r: float, h: float) -> Solid
```
A cylinder of radius `r`, from z = 0 to `h`.

```python
Solid.cone(r: float, h: float) -> Solid
```
A cone of base radius `r` and height `h`, apex up.

```python
Solid.sphere(r: float) -> Solid
```
A sphere of radius `r` about the origin.

```python
Solid.ellipsoid(rx: float, ry: float, rz: float) -> Solid
```
An ellipsoid of semi-axes `rx`, `ry`, `rz` along x, y and z about the origin: the unit sphere stretched, exact, its one face a rational NURBS (equal radii give the sphere). A radius that is not positive and finite raises `BuildError`.

```python
Solid.torus(major: float, minor: float) -> Solid
```
A torus about the z axis: `major` to the tube's centre, `minor` the tube's radius. A tube wider than its ring (`minor > major`, a spindle) builds the solid it sweeps, the outer sheet with a pole at each end on the axis; `minor == major` is refused.

```python
Solid.wedge(x: float, y: float, z: float, top_x: float) -> Solid
```
A box whose top face is `top_x` long instead of `x`: a ramp.

```python
Solid.pyramid(sides: int, r: float, h: float) -> Solid
```
A pyramid of `sides` sides (at least 3): its base the regular polygon of radius `r` on z = 0 (`r` to a corner, the first on +x), its tip at height `h`.

#### From a profile

```python
Solid.extrude(profile: Profile, frame: FrameLike, height: float) -> Solid
```
The profile on `frame`, extruded `height` along the frame's z.

```python
Solid.extrude_open(profile: Profile, frame: FrameLike, height: float) -> Solid
```
The walls only, no caps: an open sheet. Takes an open `Path.end_open()` chain as well as a closed profile.

```python
Solid.extrude_tapered(profile: Profile, frame: FrameLike, height: float, taper: float) -> Solid
```
Extrude with a draft: the walls lean out by `taper` radians as they rise (in, when negative). Every wall stays exact — a plane off a line, a cone off an arc.

```python
Solid.extrude_open_tapered(profile: Profile, frame: FrameLike, height: float, taper: float) -> Solid
```
The tapered walls without caps.

```python
Solid.draft_sheet(profile: Profile, frame: FrameLike, angle: float, length: float = 0.0, stop: 'Solid | None' = None, tolerance: 'float | None' = None) -> Solid
```
The draft sheet of `profile` drawn on `frame` (OCCT's `BRepOffsetAPI_MakeDraft`): the curve, open or closed, swept along the frame's z while leaning `angle` radians out of it to the right of its walk (outward for a closed curve walked counter-clockwise; in, when negative) — exact walls, a plane off a line and a cone off an arc, straight corners mitred. Without `stop` the walls run `length` along the z (back along it when negative); with a closed `stop` body they run along the z (back when `length` is negative) until they enter it, and only the walls still reaching back to the curve are kept. An angle of a right angle or more, a length of zero without a stop, a draft that closes the curve, or a stop body behind the curve's plane or never reached raises `BuildError`.

```python
Solid.evolved(spine: Profile, frame: FrameLike, profile: Profile, closed: bool = True, join: str = 'sharp', tolerance: 'float | None' = None) -> Solid
```
`spine` (a closed profile on `frame`, holes allowed) evolved by `profile` (OCCT's `BRepOffsetAPI_MakeEvolved`): `profile` is drawn in the spine's offset plane, its x the distance out from the spine's boundary (negative inside; into a hole, round a hole) and its y the height along the frame's z, its sides straight. Every side sweeps a band — the spine offset to the side's start ruled to the spine offset to its end, a plane off each line and a cone off each arc, a flat ring where the side is level. `closed` (the default) reads the profile as a closed region and gives the closed solid; otherwise the bands come back as a shell. `join` sharp (the default) mitres the spine's corners at every offset, round rounds the ones the offset pulls apart, which needs the profile wholly on one side of a spine with corners. A profile side that is not a line, or an offset along the profile that changes the spine's shape, raises `BuildError`.

```python
Solid.extrude_between(profile: Profile, frame: FrameLike, bottom: Slant | float, top: Slant | float) -> Solid
```
Extrude between two planes rather than two heights: `bottom` and `top` are each a `Slant` (a bare number is a flat one). With both flat this is `Solid.extrude()`; with a slope it is the mitred end of a frame member. A top that comes down to or through the bottom raises `BuildError`.

```python
Solid.extrude_open_between(profile: Profile, frame: FrameLike, bottom: Slant | float, top: Slant | float) -> Solid
```
`Solid.extrude_between()` without the caps.

```python
Solid.revolve(profile: Profile, axis: AxisLike, angle: float) -> Solid
```
The profile swung `angle` radians about `axis` (a point and a direction — see Frames). The profile's x is read as the radius and its y as the height along the axis, so it must lie to one side of it.

```python
Solid.revolve_open(profile: Profile, axis: AxisLike, angle: float) -> Solid
```
The revolved surface of an open profile: a sheet.

```python
Solid.revolve_in_plane(profile: Profile, frame: FrameLike, a: Point2, b: Point2, angle: float) -> Solid
```
The profile on `frame` swung `angle` radians about the axis through the sketch points `a` and `b` (each `(x, y)` on the frame) — the profile and its axis drawn together, as a sketch draws them, where `Solid.revolve()` reads the profile as (radius, height). The profile may lie on either side of the axis and touch it (a half-disc with its diameter on the axis turns into a ball), but not cross it. The sweep starts where the profile is drawn and turns right-handed about `b - a`, so a partial turn leaves one end of the solid over the profile itself.

```python
Solid.revolve_open_in_plane(profile: Profile, frame: FrameLike, a: Point2, b: Point2, angle: float) -> Solid
```
`Solid.revolve_in_plane()` for a curve: its segments swung into a sheet, no caps.

```python
Solid.coil(profile: Profile, axis: AxisLike, pitch: float, turns: float, taper: float = 0.0, spiral: float = 0.0) -> Solid
```
The profile coiled about `axis` (a point and a direction): read as `Solid.revolve()` reads it — x the distance from the axis, y along it — and turned `turns` times while climbing `pitch` along the axis each turn: a spring, a thread. The walls follow the helix to a few millionths of the radius (a helix is not a NURBS curve, so they are a close fit, exact at both ends); the two ends are the profile itself, flat. A profile reaching the axis, one with holes, or — from a full turn up — a pitch no taller than the profile raises `BuildError`.

```python
Solid.coil(profile: Profile, axis: AxisLike, pitch: float, turns: float, taper: float = 0.0, spiral: float = 0.0) -> Solid
```
`Solid.coil()` tapered and spiralled (Fusion's taper angle and spiral coil): every turn the profile also moves out from the axis by `pitch * tan(taper)` plus `spiral` (negative: in) — `taper` in radians inside +-pi/2, widening the coil as it climbs; a `pitch` of 0 with a `spiral` step is a flat spiral, every turn in one plane. The walls follow the motion to a few millionths of the radius. `Solid.coil()`'s refusals (the profile must stay off the axis at the far end too; turns run into each other unless the pitch is taller than the profile or the step a turn wider), and a taper or step not finite or a taper not inside +-pi/2 raises `BuildError`.

Python spells it `Solid.coil(profile, axis, pitch, turns, taper=0.0, spiral=0.0)`.

```python
Solid.loft(a: Profile, frame_a: FrameLike, b: Profile, frame_b: FrameLike) -> Solid
```
The solid between profile `a` on one frame and `b` on another: ruled walls between matching sides (both profiles need the same number of sides, and no holes), capped by the two.

```python
Solid.loft_open(a: Profile, frame_a: FrameLike, b: Profile, frame_b: FrameLike) -> Solid
```
The ruled walls without the caps.

```python
Solid.loft_through(sections: Iterable[tuple[Profile, FrameLike]]) -> Solid
```
The solid smooth through every section — a profile on its frame, in order: each wall interpolates its side across all the profiles (cubic through four or more, quadratic through three, `Solid.loft()` through two), capped by the first and the last. Every section of the result is its profile exactly, arcs and all. The profiles must have the same number of sides and no holes; otherwise raises `BuildError`.

```python
Solid.loft_through_open(sections: Iterable[tuple[Profile, FrameLike]]) -> Solid
```
The walls through the curves without the caps: an open sheet.

```python
Solid.sweep(profile: Profile, frame: FrameLike, path: SweepPath) -> Solid
```
The profile on `frame`, carried along a `SweepPath`. A straight piece is an extrusion and an arc a revolution about the arc's axis, so nothing is approximated — a circle along an arc is an exact torus wall.

```python
Solid.sweep_open(profile: Profile, frame: FrameLike, path: SweepPath) -> Solid
```
The swept walls without caps: an open sheet.

```python
Solid.extrude_feature(profile: Profile, frame: FrameLike, spec: 'FeatureSpec', target: 'Solid | None' = None, bound: 'Solid | None' = None, tolerance: 'float | None' = None) -> Solid
```
The profile on `frame` extruded as a CAD feature (Fusion's extents, SOLIDWORKS' end conditions, OCCT's prism feature), as one `FeatureSpec` says: each side — side one along the frame's z, side two the other way — ends at a distance, through all, up to next, a face of the bound body, the bound body, a vertex or a plane, each moved by an offset past the bound (negative, short of it); it may start off the profile's plane or on a face, have thin walls, and join, cut or intersect `target` in the same call, the result taking the target's colour. Faces and bodies are read off `bound` (`None`: the target). Ends on planes — a distance, a vertex, a plane, a planar face's whole plane, through all — are exact caps; a cylinder, sphere or torus face, a body or the next change between air and material runs a longer tool and trims it by booleans, keeping the piece holding the start. An operation with no target, an extent with no body to read, a face past the end, a plane holding the sweep direction, a face on another surface, a bound never met or an open chain without thin walls raises `BuildError`.

```python
Solid.revolve_feature(profile: Profile, frame: FrameLike, a: Point2, b: Point2, spec: 'FeatureSpec', target: 'Solid | None' = None, bound: 'Solid | None' = None, tolerance: 'float | None' = None) -> Solid
```
The profile on `frame` revolved as a feature about the axis through the sketch points `a` and `b` (as `Solid.revolve_in_plane()`): side one turns right-handed about `b - a`, side two the other way, a distance an angle in radians. Through all is a full turn; a vertex, or a plane or planar face holding the axis, ends it at the exact angle; any other end is side one's, side two then an angle or none. Offsets and start options raises `BuildError`.

```python
Solid.sweep_feature(profile: Profile, frame: FrameLike, path: SweepPath, spec: 'FeatureSpec', target: 'Solid | None' = None, bound: 'Solid | None' = None, tolerance: 'float | None' = None) -> Solid
```
The profile on `frame` swept along a `SweepPath` as a feature (as `Solid.sweep()`): side one none for the whole path, or up to a face, a body, the next change or a plane along it — OCCT's pipe feature up to a face. A second side, a start option or an offset raises `BuildError`.

```python
Solid.pipe(path: SweepPath, radius: float, thickness: float = 0.0) -> Solid
```
A circle of `radius` carried along a `SweepPath`, square to where it starts: a solid rod, or with a positive `thickness` a tube whose walls are that thick. The path is only borrowed, as by `Solid.sweep()`, and refused the same way.

```python
solid.extrude_faces(height: float) -> Solid
```
Every face of a sheet pushed `height` along its own normal, walled and closed: the sheet as a solid of that thickness.

```python
Solid.face(profile: Profile, frame: FrameLike) -> Solid
```
The flat sheet a profile bounds on `frame`: one planar face, each hole a hole through it, its normal the frame's z however the profile winds, every edge the exact line, arc or spline its segment is. An open sheet — raise it with `Solid.extrude_faces()`, cut it with `Solid.trim()`.

#### Placing

```python
solid.place(frame: FrameLike) -> Solid
```
A solid built about the origin moved onto `frame`: its origin to the frame's origin, its axes to the frame's (see Frames).

```python
solid.translate(dx: float, dy: float, dz: float) -> Solid
```
Moved by (`dx`, `dy`, `dz`).

```python
solid.scale(factor: float) -> Solid
```
Scaled by `factor` about the origin: every length times `factor`, exactly. `factor` must be positive and finite.

```python
solid.rotate(axis: AxisLike, radians: float) -> Solid
```
Turned `radians` about `axis` (a point and a direction).

```python
solid.mirror(plane: FrameLike) -> Solid
```
Reflected across `plane`: a frame whose z is the mirror plane's normal.

```python
solid.transform(t: 'Transform | Sequence[float]') -> Solid
```
Through the affine map `t` — a `Transform`, or 16 numbers row-major — exactly, colours and name kept. A rigid map or a similarity keeps every surface's kind; a map within 1e-6 of a similarity (`AᵀA` against `k²I`, relative to `k²`: a rotation written in float32 among them) is applied as the exact similarity nearest it, moving a point `p` by at most about `1e-6·|A|·|p|`. Any other map — a non-uniform scale, a shear — turns the curved surfaces into their exact NURBS and maps those. A singular map raises `BuildError`.

```python
solid.convert_to_nurbs(level: str = 'all') -> Solid
```
Every surface `level` selects rewritten as its exact NURBS: `"procedural"` the revolutions, extrusions and sums; `"analytic"` those and the cylinders, cones, spheres and tori; `"all"` everything, planes and edge curves too. Colours and name kept.

```python
solid.convert_to_revolution() -> Solid
```
Every cylinder, cone, sphere and torus rewritten as the exact surface of revolution it is, as OCCT's ShapeCustom_ConvertToRevolution: a line or an arc spun about the axis, with the same parameters, so no trim changes. Colours and name kept; how many surfaces it converted is on the result's `converted`. `Solid.recognize()` takes them back (ShapeCustom_SweptToElementary), and `Solid.convert_to_nurbs()` with `"analytic"` is ShapeCustom_ConvertToBSpline.

```python
solid.restrict_bsplines(max_degree: 'int | None' = None, max_segments: 'int | None' = None, continuity: int = 0, tolerance: 'float | None' = None) -> tuple[Solid, RestrictReport]
```
Every NURBS face and edge curve outside the caps refitted within them, as OCCT's ShapeCustom_BSplineRestriction, and a `RestrictReport`: a degree no higher than `max_degree`, no more than `max_segments` spans either way (`None`: no cap on either), and `continuity` (0 C0, 1 C1, 2 C2) at every interior knot — what a writer to a format with limits needs. Each refit keeps its domain, so every trim still reads its face, and lies within `tolerance` of the old geometry (`None`: `1e-4` of the body's diagonal); an edge a refit moved records the distance as its tolerance. A surface or curve that no fit within the caps brings within the tolerance is left as it was and counted as `refused`. Colours and name kept. A continuity past 2, or a degree cap not above the continuity, raises `BuildError`.

```python
solid.process(steps: 'str | Sequence[Mapping[str, Any]] | Mapping[str, Any]') -> tuple[Solid, list[dict]]
```
This solid through a healing pipeline, as OCCT's ShapeProcess, and one report record a step. `steps` is a list of steps, or `{"name": ..., "steps": [...]}`, as JSON text (or the wrapper's lists and maps); a step is `{"op": ..., "name"?: ..., parameters}` with `op` one of `sew` (`tolerance`, `vertex`), `heal` (`tolerance`, `edges`, `faces`, `holes`), `recognize` (`tolerance`), `convert_to_nurbs` (`level`), `convert_to_revolution` and `restrict_bsplines` (`max_degree`, `max_segments`, `continuity`, `tolerance`), run in order, each on the last one's result. A record carries `op`, `name` where the step has one, `changed`, and the operator's own figures. JSON that does not parse, an unknown operator or parameter, a value of the wrong kind, or a step that refuses raises `BuildError`, naming the step. The same records heal every body a file opens with, through the reader's `heal` open option.

```python
solid.purge_placement(t: 'Transform | Sequence[float]') -> tuple[Solid, Transform]
```
This solid placed by `t` made rigid, as OCCT's BRepTools_PurgeLocations: the part of `t` that scales, shears or mirrors baked into the returned solid, and the proper rigid rest of `t` — a rotation with no reflection, and the translation — as a `Transform`; placing the result by the rest is placing this solid by `t`. A uniform scale or a mirror keeps every surface's kind; a non-uniform scale or a shear turns the curved ones into their exact NURBS, and the trims lost are on the result's `Solid.inexact_trims`. A rigid, right-handed `t` comes back as itself, the solid unchanged. Opening a file does this for a body placed with a scale. A singular map raises `BuildError`.

```python
solid.inexact_trims  (attribute)
```
On a solid from `Solid.transform()` or `Solid.convert_to_nurbs()`, the trims **that call** lost: face boundaries kept only as a polyline lifted through the old surface, where no exact edge curve was left. Per call — not the solid's history — and 0 for a rigid map or a similarity, and on every other solid.

```python
solid.converted  (attribute)
```
On a solid from `Solid.convert_to_revolution()`, how many faces **that call** turned into surfaces of revolution; 0 on every other solid.

```python
solid.fit_error  (attribute)
```
On a solid from a `Morph`, how far its refitted faces stray from the true morph: 0 where the morph moved the whole body affinely and the result is exact; on one from `Solid.from_equation()` or `Solid.from_height()`, the fit's largest deviation from the formulas. `None` on every other solid.

#### Booleans

```python
solid.join(other: 'Solid', tolerance: 'float | None' = 0.05, progress: Progress = None, merge: bool = False, *, cancel=None) -> Solid
```
The union with `other`, as an exact B-rep. `merge` (off by default, so face and edge numbers stay as they were) merges the flush faces the join leaves, as `Solid.merge_flush()` does — Go takes it as a trailing `true`, Java as an overload; `Solid.cut()` and `Solid.common()` take it too. `tolerance` (0.05 by default) is the mesh tolerance the boolean decides at: both solids are meshed at it, so a tighter one is as correct and slower. It is also the resolution: two faces on one surface to within it — a peg the size of its hole, or a hair thinner — are one surface, and the join is a fit; a gap wider than it is a gap. `progress`, where the wrapper takes one, is called with a phase name and a done/total count.

Merged or not, a tracked result's {{Solid.face_origins}} name this solid as operand 0 and `other` as 1: a merged face names one origin in each input face it lies on, not the faces between the join and the merge. The same for `cut` and `common`.

```python
solid.cut(other: 'Solid', tolerance: 'float | None' = 0.05, progress: Progress = None, merge: bool = False, *, cancel=None) -> Solid
```
This solid with `other` removed.

```python
solid.common(other: 'Solid', tolerance: 'float | None' = 0.05, progress: Progress = None, merge: bool = False, *, cancel=None) -> Solid
```
What this solid and `other` share.

```python
solid.check_diagnostics(other: 'Solid | None' = None, operation: 'str | None' = None, tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> Diagnostics
```
`Solid.check()` as `Diagnostics`: one entry per finding, in order, its `code` the finding's kind. `no_faces`, `open`, `region_wall`, `non_manifold`, `face_kind`, `self_intersection`, `self_overlap` and `unmeshable` are errors, the rest warnings; `faces` and `edges` are the faces and edges the finding names (a pair's finding: the first solid's, the second's named in the message). The same arguments and refusals as `Solid.check()`.

```python
solid.section(z: float, tolerance: 'float | None' = 0.05) -> list[Profile]
```
This solid cut by the plane `Z = z`: its closed outlines there, in XY, nested into profiles with holes (boundaries counter-clockwise, holes clockwise), a line or a circle crossing kept exact and any other curve as lines within `tolerance`. A plane that misses the solid is an empty list. A `z` not finite, a `tolerance` (0.05 by default) not positive and finite, a face lying in the plane (section a little above or below it), or a crossing that does not close, raises `BuildError`.

```python
solid.section_curves(origin: Point3, normal: Point3, tolerance: 'float | None' = 0.0) -> list[SectionCurve]
```
This body cut by the plane through `origin` square to `normal`, as curves in space, as Rhino's Intersection.BrepPlane: each a `SectionCurve`, each closed section loop one closed curve, an open sheet's crossing one open curve. A crossing on a line, circle, ellipse or NURBS is that curve exactly; any other a cubic fitted at `tolerance` (0 or `None` the body's own; its `error` says how far). A face lying in the plane gives its own edges, exactly. A plane missing the body gives an empty list.

```python
solid.contour_curves(start: Point3, end: Point3, interval: float, tolerance: 'float | None' = 0.0) -> list[SectionCurve]
```
This body cut by the planes square to `end - start` through `start` and every `interval` on towards `end`, as Rhino's Brep.CreateContourCurves, as `Solid.section_curves()` cuts by one: every plane's `SectionCurve`s in plane order, each one's `plane` its index. `start` and `end` the same point, an interval not positive and finite, or more than 10,000 planes, raises `BuildError`.

```python
solid.split_sheet(tool: 'Solid', tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> Solid
```
This solid or sheet cut along `tool`'s boundary with nothing removed: each face comes back as its pieces outside `tool` and then its pieces inside, in the original face order — the start of a surface trim. `tool` must be a closed solid. Keep the pieces you want with `Solid.drop_faces()`, or split and drop in one call with `Solid.trim()`.

#### Faces and sheets

```python
solid.face_sheet(face: int) -> Solid
```
One face alone, as an open sheet: its surface, its loops and the exact curves on its edges, the rest of the solid left behind — raised by `Solid.extrude_faces()` it is the prism over that face. Keeps the face's colour.

```python
solid.drop_faces(faces: Iterable[int]) -> Solid
```
This solid without the faces listed: the rest keep their surfaces, curves and colours in their order, so an index into the result is this one's with the dropped ones closed up. Dropping every face raises `BuildError`.

```python
solid.split_faces(curves: 'NurbsCurve | Iterable[NurbsCurve]', faces: 'Iterable[int | None] | None' = None, tolerance: 'float | None' = None) -> Solid
```
This solid with its faces split along `curves` (`NurbsCurve`s), in place: still one body — a closed solid stays closed, a sheet keeps its rim — with more faces, each new face a piece of a face of this one on its own surface and every new edge the curve itself, as OCCT's SplitShape. Nothing is cut away. Curve `i` is laid on face `faces[i]`, which it must lie on, or — `faces` `None`, or an entry `None` — on every face it lies on, only where it does, so one curve can run over several faces. A curve may run past its face (what lies outside is dropped), cross other curves, and close on itself inside a face as an island; every stretch kept must end on the face's edges or on another curve's end. Exact on planes, cylinders, spheres and tori. Both pieces of a split face keep its colour and attributes; the first keeps its id, the others get new ids whose origin is the face. `tolerance` `None` is the solid's effective tolerance. `faces` not as long as `curves`, no curves, a face this solid has not, a curve off its face, a stretch stopping inside a face, a curve through a pole of its face's surface (a sphere's pole, a cone's apex), or no curve crossing any face raises `BuildError`.

```python
solid.split_along_silhouette(direction: 'Point3', tolerance: 'float | None' = None) -> Solid
```
This solid with its faces split along its silhouette seen along `direction` — a parallel view, looking along it: every face the outline runs across is cut there, into the part facing the view and the part facing away, still one body with more faces, as Fusion's silhouette split — a mould's parting line for a pull along `direction`. Exact on planes, cylinders, cones, spheres and tori where the view allows (a sphere splits on its equator, a cylinder seen side on along its two side lines), fitted within `tolerance` (`None`: the solid's effective tolerance) elsewhere. Colours, ids and attributes as `Solid.split_faces()`. A zero or non-finite direction, an outline through a pole of a face's surface (a sphere seen across its axis, a cone seen side on), or an outline that crosses no face (a box seen along an axis) raises `BuildError`.

```python
solid.split_edge(edge: 'Edge | int', fractions: 'float | Iterable[float]', tolerance: 'float | None' = None) -> Solid
```
This solid with edge `edge` split at each of `fractions` of its length — Onshape's `opSplitEdges` — measured from the start of its own range: one edge more per fraction, the pieces each an edge of their own (a line's or a circle's too), every face as it was — same surfaces, order, area, colours and attributes. Where the edge already ran through a vertex its pieces there come apart too (a primitive's rim is two half circles, so one fraction gives three arcs). The fractions may come in any order; `tolerance` `None` is the solid's effective tolerance. An edge out of range, no fractions, a fraction not strictly between 0 and 1 or given twice, or an edge whose uses carry no edge id to cut by raises `BuildError`.

```python
solid.isoclines(direction: 'Point3', angle: float, tolerance: 'float | None' = None) -> list[Isocline]
```
The isoclines of this body against the pull `direction` (normalised) at the draft angle `angle` (radians, inside (-pi/2, pi/2)): the curves on its faces where the draft angle `asin(n . d)` — as `Solid.draft_angle_at()` reads it — is `angle`, as Onshape's `opCreateIsocline`, trimmed to their faces, one `Isocline` each. Exact circles and lines on spheres, cylinders and cones; a cubic fitted within `tolerance` (`None`: the effective tolerance) elsewhere. `angle` 0 is the silhouette seen along `direction`. A face leaning at `angle` all over (a plane) gives no curve. A direction zero or not finite, or an angle outside (-pi/2, pi/2), raises `BuildError`.

```python
solid.split_along_isocline(direction: 'Point3', angle: float, tolerance: 'float | None' = None) -> Solid
```
This solid with its faces split along its `Solid.isoclines()` against `direction` at `angle` (radians) — Onshape's `opSplitByIsocline`: every face a curve crosses cut into the part leaning more than `angle` and the part leaning less, still one closed body. Colours, ids and attributes as `Solid.split_faces()`. What `Solid.isoclines()` refuses, and isoclines crossing no face, raises `BuildError`.

```python
solid.untrim(face: int, which: str = 'all', tolerance: 'float | None' = None) -> Solid
```
This solid with face `face` untrimmed, as Fusion's UntrimFeatures and Rhino's RemoveHoles: `which` `"holes"` takes every hole of the face away — a neighbour that shared one of its edges keeps it as a free edge, so a bored solid becomes an open sheet with the bore's walls hanging, and a face with no hole comes back unchanged; `"outer"` makes its outer boundary the surface's natural one — its own parameter domain where it has one, the box of the face's parameters where the surface runs on (a plane, a cylinder's length), the full turn with a seam where the face already wraps round — the holes kept; `"all"` (the default) does both. A side of the new boundary lying on an old edge of the face keeps that edge, so the face stays joined there. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. Another `which`, a face this solid has not, a face with no surface or boundary to read, a natural boundary with no extent, or a kept hole the natural boundary would touch raises `BuildError`.

```python
solid.unstitch(faces: 'Iterable[int] | None' = None, together: bool = False) -> list[Solid]
```
This solid taken apart along its edges into bodies, each a solid of its own, as Fusion's UnstitchFeatures and Rhino's UnjoinEdges: every face kept as it is, the edges between faces of one body still shared, those between bodies left free on each side. `faces` `None` (or empty): every face a one-face sheet of its own. Otherwise, with `together`, the faces listed are one body; without, each listed face is a sheet of its own; either way the faces not listed are one body per edge-connected run of them, as `Solid.lumps()` finds bodies. The bodies come back listed ones first, the rest in the order of their first faces; listed faces sharing no edge with each other come back a body each. Every face keeps its colour, id and attributes. A face this solid has not, or a face listed twice, raises `BuildError`.

```python
solid.ruled_from_edges(edges: 'Iterable[int | Edge]', ruling: str = 'tangent', distance: float = 1.0, angle: float = 0.0, direction: 'Point3 | None' = None, alternate_face: bool = False, tolerance: 'float | None' = None) -> Solid
```
A sheet of ruled faces, one off each of `edges` (edges or indices into `Solid.edge_rows`), as Fusion's RuledSurfaceFeatures from edges: each face runs from the edge `distance` (1 by default) along its `ruling` — `"tangent"` (the default: square to the edge in its face's tangent plane, away from the face: the face carried on), `"normal"` (the face's outward normal) or `"direction"` (along `direction`, normalised, not made square to the edge; given with `"direction"` and only then) — turned by `angle` radians about the edge: a positive angle tilts a tangent ruling towards the face's outward normal and a normal ruling back over the face. A negative `distance` rules the other way. The face the ruling hangs off is the edge's first, its second with `alternate_face`. The far side is exact where the ruling is constant or an affine image of the edge (a line, a direction, an arc or rim circle on a plane, cylinder, cone or sphere), fitted within `tolerance` (0 or `None`: the solid's effective tolerance) elsewhere; faces meeting along a side are sewn into one sheet, corners between edges that are not tangent left as they fall. Each ruled face takes the colour and attributes of the face it hangs off. Another `ruling`, a `direction` given without `"direction"` or missing with it, no edges, an edge out of range, a distance zero or not finite, an angle not finite, a zero direction, a ruling along the edge's tangent, or an edge with no exact curve raises `BuildError`.

```python
solid.change_seam(face: int, parameter: float, along_u: bool = True, tolerance: 'float | None' = None) -> Solid
```
This solid with face `face`'s seam moved to `parameter` along `u` (`along_u`, the default) or `v`, as Rhino's Brep.ChangeSeam: the face's surface must close on itself that way and the face go all the way round it. `parameter` is in the face's own parameters, wrapped into the period; a seam already there gives the solid back as it was. The shape, the face count and every other face are unchanged; edges crossing the new seam are cut in two at it. Cylinders, cones, spheres and tori (along `u`; a torus along `v` too) keep their surface, a closed NURBS is reseamed, a surface of revolution turning a whole turn moves its seam along its spin. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. A face this solid has not, a parameter not finite, a surface not closed that way or of a kind whose seam is not moved, a face with no seam, or a hole across the new seam raises `BuildError`.

```python
solid.divide_faces(how: str, figure: 'float | None' = None, tolerance: 'float | None' = None) -> Solid
```
This solid with its faces divided along their own isolines, still one closed body with more faces, as OCCT's ShapeUpgrade_ShapeDivide family and Rhino's SplitClosedFaces and SplitKinkyFaces. `how` `"closed"` cuts every face that goes all the way round its surface into `figure` pieces (a whole 2 to 64, 2 by default) along each way it closes — a cylinder's wall in halves, a torus in quarters, a sphere in lunes; `"angle"` cuts every face of a cylinder, cone, sphere, torus or surface of revolution turning further than `figure` radians round its axis into equal turns; `"area"` cuts every face larger than `figure` into a grid of pieces no larger, as square as the face allows; `"continuity"` cuts every face whose surface is only C0 inside it (a spline creased at a knot) there, so each piece is C1 (`figure` unused). Every cut is the surface's exact isoline, and an edge a cut ends on is split on both its faces. A face whose cuts would run into a pole it does not wrap round (a cone's rulings to its apex) is left whole. Each piece keeps its face's colour and attributes; the first keeps its id, the others get new ids whose origin is the face. `tolerance` 0 or `None` is the solid's effective tolerance. Another `how`, a `figure` missing for `"angle"` or `"area"`, a figure out of range, or a body that is not a manifold raises `BuildError`.

```python
solid.heal_small_solids(volume: 'float | None' = None, width: 'float | None' = None, mode: str = 'merge_else_remove', tolerance: 'float | None' = None) -> SmallSolidsHealed
```
This solid with its small solids healed away, as OCCT's ShapeFix_FixSmallSolid, and how many it removed, merged and kept, as a `SmallSolidsHealed`: each closed lump — an edge-connected run of faces, as `Solid.lumps()` finds them — with less volume than `volume`, or narrower than `width` (twice its volume over its area: a slab's thickness), is `"remove"`d, `"merge"`d into the solid it touches (kept where it touches none), or, with `"merge_else_remove"` (the default), merged where it can be and removed elsewhere. A merge is the exact union with the solid, not small itself, whose boundary comes within `tolerance` of it (the nearest, then the largest), and must come out one closed solid. An open sheet is never small. Kept faces keep their colours, ids and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. Another `mode`, neither threshold given, a threshold not positive, or a body whose every solid is small raises `BuildError`.

```python
solid.reshape(remove_faces: 'Iterable[int]' = (), replace_faces: 'Iterable[tuple[int, Solid]]' = (), remove_edges: 'Iterable[int | Edge]' = (), replace_edges: 'Iterable[tuple[int | Edge, NurbsCurve]]' = (), remove_vertices: 'Iterable[int]' = (), replace_vertices: 'Iterable[tuple[int, Point3]]' = (), tolerance: 'float | None' = None) -> Solid
```
This solid rebuilt with sub-shapes replaced or removed, every face that uses one rebuilt with it so the shared topology stays one, as OCCT's BRepTools_ReShape. Faces are indices, edges edges or indices into `Solid.edge_rows`, vertices indices into the vertex list, all of this solid as it is. `remove_faces` leaves their edges open on their neighbours; each `(face, sheet)` of `replace_faces` puts the sheet's faces in its place, each rim edge of the sheet running where an edge of the face ran becoming that edge. `remove_edges` joins the two faces either side of each into one — only faces on one surface (a split put back); each `(edge, curve)` of `replace_edges` gives the edge that curve on every face, between its two vertices. `remove_vertices` joins the two edges at each into one — only edges on one curve; each `(vertex, point)` of `replace_vertices` moves it there, every edge ending at it with it, refused off any of its faces. Vertices go first, then edges, then faces. A kept face keeps its colour, id and attributes; a sheet's faces and a joined face take the face they replace. `tolerance` 0 or `None` is the solid's effective tolerance. Nothing asked, an index out of range, a sub-shape named twice, an edge changed whose vertex changes too, and each refusal above raises `BuildError`.

```python
solid.merge_surfaces(other: 'Solid', tolerance: 'float | None' = None) -> Solid
```
This one-face sheet and `other` merged along a side they share into one one-face sheet, as Rhino's Brep.MergeSurfaces: both faces untrimmed — bounded by their surfaces' four sides, as a box's face is — and their surfaces joined end to end as `NurbsSurface.merge()` joins them, every point of either a point of the result, the joint left smooth where it already was. The sheet faces as this one's face does and takes its colour, id and attributes. `tolerance` 0 or `None` is the two bodies' effective tolerance. A body with other than one face, a trimmed face, no side shared within the tolerance, sides that meet only in part, or sides parametrised differently raises `BuildError`.

```python
solid.replace_faces(faces: Iterable[int], target: 'Solid', target_face: int = 0, tolerance: 'float | None' = None) -> Solid
```
This solid with the faces at `faces` replaced by face `target_face` (0 by default) of `target` — its surface, trimmed to fit — as Fusion's ReplaceFaceFeatures. The faces go; every face beside them is grown or cut back on its own surface until it meets the target's surface — the edge it shared with them becomes the exact curve the two surfaces meet on, and each straight edge running up to it is carried along its line (with one face replaced, a curved edge too: its end found where the target and the two faces along it meet) — and the target's surface, trimmed by those new edges, closes the solid, facing the way the replaced faces faced. A box's top replaced by a slanted plane is the box cut (or grown) to the plane; by a sphere, a domed box. A NURBS face beside them too small to reach the target is grown past its side first. The new face is the last face of the result and takes the first replaced face's colour, id and attributes; the others keep theirs, in their order. `tolerance` 0 or `None` is the bodies' effective tolerance. No faces or one this solid has not, a solid that is not closed, a target face the target has not, an edge to carry that is not straight with several faces replaced, an edge the target cuts back past its far end, a target the faces beside never reach or meet in no curve, a target cutting through any other edge of the solid, or a result that does not close raises `BuildError`.

```python
solid.delete_faces(faces: Iterable[int], mode: str = 'heal', tolerance: 'float | None' = None) -> Solid
```
This solid with the faces at `faces` taken away and the gap they leave dealt with as `mode` says, as OCCT's defeaturing, Fusion's DeleteFaceFeatures and FeatureScript's opDeleteFace. The heal mode (the default) grows the faces round the gap on their own surfaces until they close it: a boss, a pocket, a blind or a through hole comes off, a round or a chamfer is taken back — along an edge, all round a face, at a boss's foot — and a step or a slot open at the side closes, each new edge the exact curve the faces meet on and each new corner where their surfaces cross. The patch mode fills each ring of edges round the gap with a flat face of its own; the open mode leaves it open, a sheet. The faces left keep their order, colour, id and attributes; a patch comes after them with the first deleted face's. `tolerance` 0 or `None` is the solid's effective tolerance. No faces or one this solid has not, every face, a solid that is not closed (to heal or patch), and a gap the faces round it cannot close — parallel faces, surfaces that never meet, a face touching the deleted ones at a corner only, a ring that is not flat to patch — raises `BuildError`, each by its reason.

```python
solid.move_faces(faces: Iterable[int], t: 'Transform | Sequence[float]', tolerance: 'float | None' = None) -> Solid
```
This solid with the faces at `faces` carried through the rigid map `transform` (a rotation and a translation) and the faces round them following: each grown or cut back on its own surface, its edges with them made again as the exact curves they now meet on — FeatureScript's opMoveFace, NX's MoveFaceBuilder. A hole moves across its face, a boss slides or turns on its base, a wall leans; a free-form face moves with its control points. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. No faces or one this solid has not, a map that is not rigid, faces round them that do not meet the moved ones, and a move too large for the edges to follow — an edge that would shrink away or turn round, a flat face's edges crossing — raises `BuildError`.

```python
solid.scale_faces(faces: Iterable[int], t: 'Transform | Sequence[float]', tolerance: 'float | None' = None) -> Solid
```
This solid with the faces at `faces` scaled in place by `transform` — a scale about a point, uniform (`Transform.scale()`) or by its own positive factor along each of three square axes (`Transform.scale_xyz()`) — and the faces round them following, each grown or cut back on its own surface, as NX's local scale: a boss made larger, wider or taller on its base, a hole widened, a pocket stretched in place. An edge between two scaled faces is the scale's exact image of the old one; every edge and corner they share with the rest is found again where the surfaces meet. Under a uniform scale every surface keeps its kind; under an uneven one a plane stays a plane, a free-form face moves with its control points, and a cylinder or a cone keeps its kind with its axis along one of the scale's axes and the two across it alike. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. No faces or one this solid has not, a map that is not a scale (a rotation, shear or mirror in it, a factor not positive), a face with no exact image under an uneven scale (a cylinder or cone off the scale's axes, a sphere, a torus), and a scale the faces round them cannot absorb — an edge that would shrink away, turn round or run into another — raises `BuildError`.

```python
solid.relate_faces(faces: Iterable[int], reference: int, relation: str, distance: 'float | None' = None, plane: 'FrameLike | None' = None, tolerance: 'float | None' = None) -> Solid
```
This solid with the faces at `faces` moved so that the first of them stands in `relation` to the face `reference` — the shortest turn and slide that does it, the rest of `faces` riding with the first and the faces round them following, each grown or cut back on its own surface — as NX's relate commands: coplanar (two planes: onto the reference's plane, facing either way), parallel (two planes' normals or two axes; with `distance`, a moved plane or axis then set that far from a reference plane, out along its outward normal where positive, or an axis that far from a reference axis), perpendicular (two planes' normals or two axes made square), coaxial (two of cylinder, cone and torus: the axis onto the reference's), tangent (a plane and a cylinder along it or a sphere, two cylinders on parallel axes, two spheres: slid until they touch, outside or inside whichever is nearer), symmetric (onto the reference's mirror image across `plane`, a frame whose z is the normal) and equal radius (each face, a cylinder, a sphere or a torus, given the reference's radius, as `Solid.resize_faces()`). A turn is made about the moved face's centre; faces already related come back as they are. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. No faces or one this solid has not, the reference among the moved faces, a relation the two faces' kinds cannot take (coplanar across a cylinder, tangent between two planes, a free-form face in any), a distance with any relation but parallel, and a move the faces round them cannot absorb — an edge that would shrink away, turn round or run into another — raises `BuildError`.

```python
solid.face_dimension(kind: str, a: int, b: 'int | None' = None) -> float
```
The dimension `kind` between faces `a` and `b`: linear (the distance between two parallel elements — planes, a cylinder's, cone's or torus's axis, a sphere's centre — along their common square), angular (the angle between two planes' outward normals, radians, 0 to pi) or radial (face `a`'s radius — a cylinder's, a sphere's, a torus's tube — with no `b`). What `Solid.drive_dimension()` reads before it sets a new value. A face this solid has not, faces the kind does not take (a linear dimension across faces that are not parallel, an angular one off two planes, a radial one on a plane or a cone) and a free-form face raises `BuildError`.

```python
solid.drive_dimension(kind: str, a: 'int | Iterable[int]', b: 'int | Iterable[int] | None', value: float, side: str = 'first', tolerance: 'float | None' = None) -> Solid
```
This solid with the dimension `kind` (as `Solid.face_dimension()`) between the first of the faces `a` and the first of the faces `b` set to `value`, the faces moving to make it so, as NX's linear, angular and radial dimensions on faces: `side` first moves `a`'s faces (the first and the faces riding with it), second `b`'s, both each half the change the opposite ways, and the faces round them follow, each grown or cut back on its own surface. A linear dimension slides along its common square; an angular one (radians) turns about the line the two planes meet on; a radial one gives each face of `a` the radius `value` (no `b`). A value it already has gives the solid back as it is. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. A face on both sides, a value that is not finite (negative for a distance, outside 0 to pi for an angle, not positive for a radius), the refusals of `Solid.face_dimension()`, elements that coincide (no direction to drive along), parallel planes for an angle (no line to turn about), and a move the faces round them cannot absorb raises `BuildError`.

```python
solid.move_face_poles(face: int, poles: 'Iterable[Sequence[int | None]]', offsets: 'Iterable[Sequence[float]]', weights: 'Iterable[float | None] | None' = None, degree_u: int = 0, degree_v: int = 0, spans_u: int = 0, spans_v: int = 0, free: bool = False, absolute: bool = False, tolerance: 'float | None' = None) -> Solid
```
This solid with face `face` edited by its control points, as SOLIDWORKS' freeform and NX's X-form: the face read as the net `Solid.face_poles()` gives with the same grid, and each pole `(i, j)` of `poles` (a whole row or column where one index is left open) moved by its offset — or to it, with `absolute` — its weight set where one is given. Offsets on one pole add up. A pole whose basis reaches one of the face's edges shapes that edge and is held: the edges, corners and faces round it stay exactly as they were, so the body stays closed — a box's top pushed into a dome by its interior poles. With `free` the held poles move too, and the faces round it grow or shrink on their own surfaces to meet the new one. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. A face out of range, no poles, a pole outside the net, an offset or weight not finite (a weight not positive), a position for a whole row or column, a held pole moved without `free` — named by the pole, the edge, the face across it and how far the edge would move — faces round it that cannot follow, and a face that would fold over raises `BuildError`.

```python
solid.offset_faces(faces: Iterable[int], distance: float, tolerance: 'float | None' = None) -> Solid
```
This solid with each face at `faces` moved `distance` out along its own normal (in where negative) and the faces round them following, as FeatureScript's opOffsetFace and Fusion's OffsetFacesFeature: a plane slides, a cylinder's, a cone's, a sphere's or a torus's radius changes about the same axis, a free-form face is offset within the tolerance. Unlike `Solid.offset()`, only these faces move. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. No faces or one this solid has not, a distance zero or not finite, a surface that cannot be offset that far, and the refusals of `Solid.move_faces()` raises `BuildError`.

```python
solid.resize_faces(faces: Iterable[int], radius: float, tolerance: 'float | None' = None) -> Solid
```
This solid with each face at `faces` — on a cylinder, a cone, a sphere or a torus — given the radius `radius` about the same axis or centre (a cone its radius at its frame, the half-angle kept; a torus its tube radius) and the faces round them following: a hole's or a boss's diameter changed in place, as NX's ResizeFaceBuilder. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. No faces or one this solid has not, a radius not positive, a face on another kind of surface, and the refusals of `Solid.move_faces()` raises `BuildError`.

```python
solid.detect_features(kinds: 'Iterable[str] | None' = None, max_size: float = 0.0) -> list[DetectedFeature]
```
The holes, rounds, chamfers, bosses, pockets and notch blends of this solid, as `DetectedFeature`s, as ACIS's api_detect_features: those of `kinds` (any of hole, round, chamfer, boss, pocket and notch; none named, all of them) no larger than `max_size` (0, the default, any size). A hole is a round one, blind or through, its size its diameter; a round's size is its radius, a chamfer's its distance; a boss stands out of one face and a pocket is sunk into one, each sized by its largest extent; a notch blend is a concave round at the root of a notch, between two planes facing each other across it, sized by its radius. A face belongs to one feature at most — a round inside a boss is part of the boss. Holes, bosses and pockets come first, then rounds and chamfers by face. A size negative or not finite raises `BuildError`.

```python
solid.remove_features(kinds: 'Iterable[str] | None' = None, max_size: float = 0.0, tolerance: 'float | None' = None) -> Solid
```
This solid with the features `Solid.detect_features()` finds of `kinds` no larger than `max_size` deleted and healed, as ACIS's api_remove_features: all in one edit where they heal together, else one at a time, each that does not heal left as it was. A solid with none comes back as it is. The faces left keep their colour, id and attributes. `tolerance` 0 or `None` is the solid's effective tolerance. A size negative or not finite raises `BuildError`.

```python
solid.label_blends(kinds: 'Iterable[str] | None' = None, max_size: float = 0.0) -> Solid
```
This solid with its blends labelled, as NX's label chamfer and label notch blend: every round, chamfer and notch blend `Solid.detect_features()` finds of `kinds` (any of round, chamfer and notch; none named, all three) no larger than `max_size` gets the face attributes `blend` (`round`, `chamfer` or `notch`) and `blend_size` (its radius or distance). The labels ride with their faces through later edits as any face attribute does, and a query's attribute step picks them. A kind that is not a blend, or a size negative or not finite, raises `BuildError`.

```python
solid.pattern_faces(faces: Iterable[int], transforms: 'Iterable[Transform | Iterable[float]]', tolerance: 'float | None' = None) -> Solid
```
This solid with the feature the faces at `faces` make — a boss, a rib, a pocket, a hole: faces whose border with the rest is one or more flat rings — copied through each of `transforms` (rotations, translations or reflections; a reflection mirrors it), as NX's pattern face and mirror face: the feature is closed by flat patches into a tool and each copy joined on (a boss) or cut away (a pocket, a hole). The original stays. `tolerance` 0 or `None` is the solid's effective tolerance. No faces or one this solid has not, faces that do not close into a feature, no transforms, a map that stretches or shears, and the boolean's own refusals raises `BuildError`.

```python
solid.extend_faces_to_connect(face_a: int, face_b: int, tolerance: 'float | None' = None) -> Solid
```
This body with faces `face_a` and `face_b` extended — or cut back — until they meet, as Rhino's Brep.ExtendBrepFacesToConnect: on each, the free edge nearest the other face's surface is moved onto that surface, the straight edges beside it carried along their lines to it, the edge itself the exact curve the two surfaces meet on; where the two new edges have the same ends the faces share one edge there, joined. Every face keeps its index, colour, id and attributes. `tolerance` 0 or `None` is the body's effective tolerance. A face the body has not, the same face twice, a face with no free edge, an edge beside the moved one that another face shares or that is not straight, an edge cut back past its far end, or surfaces that meet in no curve through the moved corners raises `BuildError`.

```python
solid.trim(tool: 'Solid', keep: Literal['outside', 'inside'] = 'outside', tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> Solid
```
This sheet (or solid) cut along the closed `tool`'s boundary and the pieces on one side thrown away: `keep` `"outside"` (the default) keeps what lies outside the tool — a hole punched through — and `"inside"` what lies within it. Nothing on the kept side raises `BuildError`. `tolerance` and `progress` as for `Solid.join()`.

```python
solid.split_by_curve(curve: 'NurbsCurve', direction: 'Point3 | None' = None, tolerance: 'float | None' = 0.05) -> Solid
```
This sheet cut along `curve` — a `NurbsCurve` lying on it, typically projected or pulled onto it — with nothing removed: each face comes back as its pieces outside the cutter and then its pieces inside, as `Solid.split_sheet()` orders them. The cutter is the curve run along `direction` (`None`: the mean of the sheet's normals along the curve) through the whole sheet, so the cut follows the curve wherever the sheet is one layer along that direction. A closed curve's inside is the island it bounds; an open curve's is the side left of its run, seen from where `direction` points, and an open curve is run on straight past both ends, so it should reach the sheet's boundary. Where the cut lies on the curve — a curve drawn on the sheet — the rim is one edge carrying the curve's own span exactly, its ends on the curve, so another sheet built along the same curve sews to it with `Solid.join_sheets()`. A direction that is zero, or a curve running along it, raises `BuildError`.

```python
solid.trim_by_curve(curve: 'NurbsCurve', keep: Literal['outside', 'inside', 'left', 'right'] = 'outside', direction: 'Point3 | None' = None, tolerance: 'float | None' = 0.05) -> Solid
```
This sheet cut along `curve` and one side thrown away (see `Solid.split_by_curve()`): `keep` `"outside"` (the default) keeps the sheet with the hole a closed curve cuts, `"inside"` the island; for an open curve `"left"` (the same as `"inside"`) keeps the side left of its run seen from where `direction` points, `"right"` the other. Nothing on the kept side raises `BuildError`. The kept pieces keep their faces' colours.

```python
solid.trim_by_sheet(tool: 'Solid', keep: Literal['front', 'back'] = 'front', point: 'Point3 | None' = None, extend: bool = False, tolerance: 'float | None' = 0.0) -> Solid
```
This sheet trimmed by the open sheet `tool`, flat or curved: cut where the tool crosses it, and the pieces on one side of the tool kept — `keep` `"front"` (the default) those in front of the tool's faces, where their normals point, `"back"` those behind, or, with `point` given, those on the side the point lies on. The new edges are the exact crossings. With `extend` a one-face tool is first run on past this sheet, so one that stops short still cuts it through. A tool that cuts nothing through (pass `extend`), nothing on the side kept, or a point on the tool raises `BuildError`.

```python
solid.mutual_trim(other: 'Solid', keep: Literal['front', 'back'] = 'front', point: 'Point3 | None' = None, other_keep: Literal['front', 'back'] = 'front', other_point: 'Point3 | None' = None, tolerance: 'float | None' = 0.0) -> tuple[Solid, Solid]
```
This sheet and `other` trimmed against each other: this one keeps `keep`'s (or `point`'s) side of `other`, and `other` keeps `other_keep`'s (or `other_point`'s) side of this one, each read as `Solid.trim_by_sheet()` reads it. Each must cut the other through. This sheet first, then `other`; they meet along the crossing, each with its own copy of the edge, so `Solid.join_sheets()` sews them into one. Either trim failing raises `BuildError`.

```python
solid.flange(edges: 'Iterable[Edge | int]', section: 'NurbsCurve', tolerance: 'float | None' = 0.001, join: bool = True) -> Solid
```
A section swept along each of `edges` — naked edges of this sheet, bordered by one face — on the face's own frame, the new sheets sewn to this one: at every point of the edge the section's `x` runs outward from the face (square to the edge, in its tangent plane) and its `y` along the face's normal, so a section from `(0, 0)` to `(0, -10)` turns the edge under by 10 all along it however the panel curves — a flange round an opening, a wheel arch's lip, a door-seal return — `(0, 0)` to `(10, 0)` carries the face on, and a lip stands proud with `y > 0`. `section` is a `NurbsCurve` in the plane `z = 0` starting at the origin. With `join` false the sweeps come back alone, sewn to each other. Each is fitted within `tolerance`, and its side along the edge too; `sheet_error` says how close. An edge bordered by two faces, a section not starting at the origin, or sweeps that did not sew on raises `BuildError`.

```python
solid.extrude_to(edges: 'Iterable[Edge | int]', direction: 'Point3', target: 'Solid', tolerance: 'float | None' = 0.001, join: bool = True) -> Solid
```
Each of `edges` — naked edges of this sheet — slid along `direction` until it meets `target`: every point of the edge travels along the direction to its first hit on `target`'s faces (the trimmed faces, not their whole surfaces). One wall per edge, the edge's own curve swept straight and bounded by the curve through the hits, fitted within `tolerance` of every hit (`sheet_error`), so the wall shares the edge exactly and meets the target within the tolerance — a wheel arch cut in a panel run in to the well's inner wall as its liner. The walls come back sewn to this sheet, or alone with `join` false. A direction of no length, or a point whose line misses the target (named), raises `BuildError`.

```python
solid.split_along_curve(curve: 'NurbsCurve', tolerance: 'float | None' = 0.01) -> Solid
```
This sheet cut along `curve`, a `NurbsCurve` lying on it (within ten times `tolerance`), with no direction: each face is cut in its own parameters where the curve crosses it, so the cut follows the curve however far the sheet rolls, and runs on across the seams of a joined sheet. An open curve is carried on along the sheet past both ends to its boundary; a closed one cuts out the island it bounds. Nothing is removed. Where the cut lies on the curve the rim is one edge carrying the curve's own span exactly. A curve that leaves the sheet raises `BuildError`.

```python
solid.panel_gap(curve: 'NurbsCurve', gap: float = 4.0, flange: float = -10.0, tolerance: 'float | None' = 0.01) -> tuple[Solid, Solid]
```
This sheet parted along `curve` (lying on it, as for `Solid.split_along_curve()`) into two panels with a shut line between them — a car body's panel gap: each trimmed back `gap / 2` from the curve, measured along the sheet, and given a flange `flange` along the faces' outward normals on the edge it was cut back to (negative turns it under; 0 for none). Only the cut edges are flanged, not the sheet's own edges, and each flange ends square where the curve runs off the sheet. The panel left of the curve's run (seen from the outward side) first, then the right one; a loop run counter-clockwise from that side has the island on its left. A curve that leaves the sheet, or a gap that leaves nothing of a panel, raises `BuildError`.

```python
Solid.join_sheets(sheets: 'Iterable[Solid]', tolerance: 'float | None' = 0.0) -> tuple[Solid, JoinReport]
```
Separate sheets joined into one body, their faces in order, beside a `JoinReport` of what was done: every two naked edges whose ends and curves agree within `tolerance` (0: a rounding of the body's size) sewn into one edge — a gap closed is kept as that edge's own tolerance, nothing moves — the faces turned to agree across their edges, and a closed result turned to face out: a solid `Solid.cut()`, `Solid.mass()` and the writers take like any other. Edges that carry exact curves are compared to the tolerance however coarsely each sheet sampled them. One sheet's edge running along part of another's is not sewn and stays naked. No sheets, a negative tolerance, or faces that cannot be turned to agree (a one-sided surface) raises `BuildError`.

```python
solid.mirror_join(plane: FrameLike, snap: float = 0.0, tolerance: 'float | None' = 0.0) -> tuple[Solid, SymmetryReport]
```
This half and its reflection across `plane` (a `Frame`, its z the plane's normal) joined into one symmetric body — half a car, a hull or a bottle modelled once and mirrored — the half's faces first, beside a `SymmetryReport` of how well the seam on the plane meets. With `snap` above 0, every NURBS face that is its whole surface and has a side whose control points all lie within `snap` of the plane is squared to it first: that side pulled onto the plane and the next row of control points stood straight off it along the plane's normal, keeping its distance from the plane. The surface then crosses the plane at 90 degrees, so it meets its mirror tangent and curvature continuous; nothing past that row moves, and neighbouring faces along the plane whose shared side agrees are squared alike and sew back. `snap` 0 mirrors the half as it is, a crease wherever it leans. The halves are sewn within `tolerance` (0: a rounding of the body's size). A half on both sides of the plane, no edge of it on the plane, or a face that cannot be squared (its next row on the plane or past it) raises `BuildError`.

```python
solid.pattern(transforms: 'Iterable[Transform | Iterable[float]]', tolerance: 'float | None' = None) -> tuple[Solid, PatternReport]
```
This body and its copies at `transforms` (rigid `Transform`s, typically from `Pattern`, instance 0 the identity keeping the original) as one body — a pattern of bodies — beside a `PatternReport`. Copies apart from each other are put together with no boolean at all; copies that overlap are joined, one boolean a group. No transforms, or one that is neither rigid nor a mirror, raises `BuildError`.

```python
solid.pattern_feature(tool: 'Solid', op: str, transforms: 'Iterable[Transform | Iterable[float]]', tolerance: 'float | None' = None) -> tuple[Solid, PatternReport]
```
`tool` — any closed solid, typically a `_tool` call's result — placed at each of `transforms` and applied to this body by `op`, `"cut"` or `"join"`: a pattern of features, Fusion's compute type *identical*, beside a `PatternReport`. Copies apart from each other are one multi-lump tool and **one** boolean, however many there are; overlapping copies fall into a few groups. A copy that shares no volume with the body is missed: dropped for a cut, kept as a body of its own for a join. An unknown `op`, no transforms, one neither rigid nor a mirror, or a tool that is not closed raises `BuildError`.

```python
solid.hole(points: 'Point3 | Iterable[Point3]', diameter: float, *, direction=None, extent='through', depth=None, tip_angle=math.radians(118), face=None, head=None, head_diameter=0.0, head_depth=0.0, head_angle=math.radians(90), thread=None, thread_depth=None, thread_modelled=True, left_handed=False, tolerance=None) -> tuple[Solid, HoleReport]
```
This body drilled at `points` — one point, or several: one hole each, all of one spec, in one cut — beside a `HoleReport`. The bore is an exact cylinder of `diameter`, a counterbore an exact cylinder, a countersink and a drill point exact cones. `direction` is the drilling direction, into the material, shared by every point; `None` drills each point along the inward normal of the face it lies on (on an edge, the lowest-numbered face's).

`extent`: `"through"` everything ahead of the point; `"blind"`, `depth` of full bore then a drill point of included angle `tip_angle` (0 or pi: a flat bottom); `"to_face"`, until the axis first meets face `face`, the bore ending on it whatever its shape; `"to_next"`, until the bore first leaves the material (OCCT's thru-next). `head`: `None`, `"counterbore"` (`head_diameter` across, `head_depth` deep) or `"countersink"` (`head_diameter` across at the point, included angle `head_angle`), measured from the point. Angles in radians. An unknown choice, a diameter not positive, a depth or face its extent does not take, a head not wider than the bore, an angle out of range, a point not on a face with no direction, a hole that removes nothing, or a face the axis never meets raises `BuildError`.

**Tapped holes**: `thread` (a designation or a `ThreadSize`) taps every hole. A `diameter` of 0 is then the tap drill (`major - pitch`), a given one must lie in the thread's internal band, and a head must be wider than the major. The thread starts at the point (a counterbore's floor) and runs `thread_depth` (`None`: the bore's length). `thread_modelled` cuts it in one more boolean after the holes; false drills the bore alone and writes a cosmetic record on each hole's bore face (`Solid.thread_record()`). `left_handed` climbs the other way; the report's `thread_depths` has one per hole.

```python
solid.hole_tool(points: 'Point3 | Iterable[Point3]', diameter: float, *, direction=None, extent='through', depth=None, tip_angle=math.radians(118), face=None, head=None, head_diameter=0.0, head_depth=0.0, head_angle=math.radians(90), thread=None, thread_depth=None, thread_modelled=True, left_handed=False, tolerance=None) -> Solid
```
The tool `Solid.hole()` cuts with, from the same arguments: a closed solid, one lump a point — for `Solid.pattern_feature()` or a boolean of your own. A modelled thread's coils are joined into it (one more boolean, the tool's alone).

```python
solid.dome(face: int, height: float, shape: str = 'spherical', inward: bool = False, tolerance: 'float | None' = None, continuous: bool = False) -> Solid
```
This body with a dome `height` high on planar face `face` (SOLIDWORKS' dome). The face's outer loop gives a centre (its area centroid) and a reach (its furthest point from the centre); `shape` `"spherical"` is the sphere through that furthest point whose top stands `height` above the centre, `"elliptical"` the half ellipsoid of revolution with the reach across and `height` up — both exact. On a disc the cap's rim is the face's edge; on any other face the cap is cut back to the face's prism, rising straight from its edges. `inward` cuts the same cap into the body (a dish) instead of joining it. Another `shape`, a height not positive or a face that is not planar raises `BuildError`.

```python
solid.dome(face: int, height: float, shape: str = 'spherical', inward: bool = False, tolerance: 'float | None' = None, continuous: bool = False) -> Solid
```
`Solid.dome()` with `continuous` (SOLIDWORKS' continuous dome): on a convex polygon face, the outline's own shape carried smoothly up to the top — a square face a square dome, each section from the centre to an edge the same curve scaled to reach it, the hips exact. A band of a cylinder or cone (a face all the way round its axis between two circles) is domed along its normal by `Solid.dome()` as well: a barrel, or inward a waist. A continuous dome on a face that is not a convex polygon, has holes or is curved raises `BuildError`.

Python spells it `dome(face, height, shape, inward, tolerance, continuous=True)`.

```python
solid.slot(face: int, centre: 'Point3', direction: 'Point3', length: float, kind: str, dims: 'Sequence[float]', tolerance: 'float | None' = None) -> Solid
```
This body with a slot (NX's slot) cut into planar face `face`: a cutter of section `kind` run along a straight line on the face through `centre` in `direction` (both laid onto the face), `length` long overall at the face. `kind` and its `dims`, as NX names them: `"rectangular"` (width, depth), `"ball_end"` (ball diameter, depth), `"u"` (width, depth, corner radius), `"t"` (top width, top depth, bottom width, bottom depth), `"dovetail"` (width at the face, depth, the flanks' angle to the face in radians). Each end is half the cutter; every face exact. Another kind, a dimension not positive, a section that cannot be, a face not planar, a direction along its normal or a length no longer than the width raises `BuildError`.

```python
solid.slot_through(face: int, centre: 'Point3', direction: 'Point3', start_face: int, end_face: int, kind: str, dims: 'Sequence[float]', tolerance: 'float | None' = None) -> Solid
```
`Solid.slot()` run from where its line crosses planar face `start_face` to where it crosses `end_face`, out through both (NX's thru slot). Besides `Solid.slot()`'s refusals, a thru face the line runs along or the two faces the same raises `BuildError`.

```python
solid.groove(face: int, at: 'Point3', kind: str, dims: 'Sequence[float]', tolerance: 'float | None' = None) -> Solid
```
This body with a groove (NX's groove) turned round cylindrical face `face`, centred on the station `at` (laid onto the axis): section `kind` and `dims` as `Solid.slot()` reads them, the width along the axis, the depth in from a shaft's face (out from a bore's). `Solid.slot()`'s section refusals, a face that is not a cylinder and a groove reaching the axis raises `BuildError`.

```python
solid.fill_pattern(face: int, tool: 'Solid', op: str, spacing: float, *, layout='square', margin=0.0, angle=0.0, origin=None, tolerance=None) -> tuple[Solid, FillReport]
```
`tool` (a closed solid) copied over planar face `face` on a grid, as many copies as fit, and applied by `op` (`"cut"` or `"join"`) in one boolean — SOLIDWORKS' fill pattern — beside a `FillReport`. `layout` `"square"` (rows and columns `spacing` apart), `"hexagonal"` (each copy `spacing` from its six neighbours) or `"circular"` (rings `spacing` apart round the origin). The grid lies in the face's plane through `origin` (`None`: the face's boundary centroid), its first axis the face frame's x turned `angle` radians about the outward normal. The tool as given is the copy at the origin, the others it moved (never turned); a copy is kept when the circle round it, seen along the normal, lies inside the face `margin` clear of every edge, holes included. Another `op` or `layout`, a face that is not planar, a spacing not positive, or no copy that fits raises `BuildError`.

```python
solid.half_space(face: int, point: 'Point3', reach: 'Solid', tolerance: 'float | None' = None) -> Solid
```
The solid on `point`'s side of face `face`'s whole surface, for a boolean with `reach` (OCCT's `BRepPrimAPI_MakeHalfSpace`). Bounded, not infinite: a finite solid covering `reach` with room to spare, so cutting, joining or intersecting `reach` with it is what the infinite half-space would give. A plane gives a box standing on it; a cylinder, sphere or torus their inside, or a box round `reach` less it outside. A cone, a surface of revolution or a NURBS face, or a point on the surface, raises `BuildError`.

```python
solid.point_cloud(count: 'int | None' = None, density: 'float | None' = None, seed: int = 0, tolerance: 'float | None' = None) -> list[CloudPoint]
```
This body's faces sampled as points (OCCT's `BRepLib_PointCloudShape`): `count` points, or `density` points per unit area — give one — spread evenly by area, each on its face's exact surface with the face's outward unit normal, as `CloudPoint`s. The same body, count, tolerance and `seed` give the same points on every platform. Neither or both of `count` and `density`, a density not positive, or more than 10 000 000 points raises `BuildError`.

```python
solid.mid_surface(max_thickness: 'float | None' = None, tolerance: 'float | None' = None) -> MidSurface
```
The mid-surface of this thin body (SOLIDWORKS' mid-surface), as a `MidSurface`: the sheet halfway between its paired opposite faces, each patch with its wall's thickness. Two faces pair where one is an offset of the other laid behind it across the material — parallel planes; coaxial cylinders, cones, spheres and tori; free forms by sampling — each the other's nearest. Paired faces are grouped by thickness and one side of each group offset half its thickness inward as one sheet: walls meet sharp on their mid-planes, a bend's mid-cylinder runs on into its flanges, a rib's one-face group reaches down to the mid-plane of the face it stands on; the groups are joined and sewn. A face with no partner is a side where it lies within a wall's thickness of one, else it is reported in `unmatched` rather than guessed at. `max_thickness` bounds how far apart two paired faces may lie (`None`: a quarter of the body's diagonal). No two faces that pair raises `BuildError`.

```python
solid.middle_path(start: int, end: int, tolerance: 'float | None' = None) -> NurbsCurve
```
The spine of this pipe-like body from planar face `start` to planar face `end` (OCCT's `BRepOffsetAPI_MiddlePath`): a cubic B-spline through the area centroids of sections cut square to it, marched from the start face. A prism's is the straight line between its end faces' centroids, a bent tube's its bore's centre line. Its `NurbsCurve.fit_error` is the largest distance from it to a section centroid between the marched ones. A face missing or not a plane, one face given twice, or a march that does not reach the end face raises `BuildError`.

```python
solid.edge_deviations() -> list[EdgeDeviation]
```
How far each edge's exact 3D curve strays from each face it bounds (OCCT's `BRepLib_CheckCurveOnSurface`), one `EdgeDeviation` an edge and face: the lifted pcurve's distance from the curve where the edge has a pcurve, else the curve's distance from the face's surface; the worst, refined, and where along the curve it is. A seam's two pcurves give one row, the worse.

```python
solid.thread(face: int, size: 'str | ThreadSize | None' = None, *, pitch=None, diameter=None, length=None, offset=0.0, reverse=False, left_handed=False, angle=None, starts=1, tolerance=None) -> tuple[Solid, ThreadReport]
```
This body with a screw thread cut into cylindrical face `face` — external on a rod, internal in a bore (the face's normal decides) — beside a `ThreadReport`. The cutter is one coil of the basic ISO 68-1 profile at `angle` (the included flank angle, radians; 60 degrees by default), cut in **one** boolean.

`size` is a designation (`"M10"`, `"m10 x 1.25"`, `"1/4-20"`: `thread_size`'s forgiving lookup) or a `ThreadSize`; without one, `pitch` is required and `diameter` is the major (`None`: the face's diameter on a rod, the face taken as the basic minor in a bore). The face must lie in the thread's band: external `[D2, D + P/8]`, internal `[D1 - P/8, D2]`. The span runs along the axis from the face's open end (air past it: a rod's tip, a bore's mouth; else the end lower along the face cylinder's axis; `reverse` the other) after `offset`, for `length` (`None`: the rest of the face). Where it ends at an open end the groove runs out through it; elsewhere the coil stops on its own cap, under a pitch short (no run-out). `left_handed` climbs the other way. `starts` cuts that many threads side by side, a pitch apart, each of lead `starts x pitch`. On a cone under 45 degrees the thread tapers with it (a pipe thread's size needs a cone tapering 1 in 16 on the diameter), the major read where the span starts. A face past the end or not cylindrical, a size not in the table, a size and a pitch or diameter both given, neither, figures not positive, an angle out of range, the face outside the band, the span past the face, or a cut that removes nothing raises `BuildError`.

```python
solid.thread_tool(face: int, size: 'str | ThreadSize | None' = None, *, pitch=None, diameter=None, length=None, offset=0.0, reverse=False, left_handed=False, angle=None, starts=1, tolerance=None) -> Solid
```
The cutter `Solid.thread()` cuts with, from the same arguments: one closed coil.

```python
solid.cosmetic_thread(face: int, size: 'str | ThreadSize | None' = None, *, pitch=None, diameter=None, length=None, offset=0.0, reverse=False, left_handed=False, starts=1, tolerance=None) -> Solid
```
This body unchanged but for a cosmetic thread on face `face`: validated as `Solid.thread()` validates it (60 degree flanks), its figures written as the face's attributes `thread.designation`, `thread.major`, `thread.pitch`, `thread.length`, `thread.offset`, `thread.internal`, `thread.left_handed` and `thread.reverse` — strings, so they go wherever face attributes go, and every verb carries them to the faces of its result. Refused as `Solid.thread()` is.

```python
solid.thread_record(face: int) -> ThreadRecord | None
```
Face `face`'s cosmetic thread as a `ThreadRecord`, or `None` where it carries no complete record (every `thread.*` attribute present and parsable). A face past the end raises `BuildError`.

```python
solid.thread_records() -> list[tuple[int, ThreadRecord]]
```
Every face's cosmetic thread, as `(face, record)` pairs in face order.

```python
solid.wrap_curve(face: int, curve: 'NurbsCurve', *, anchor=None, plane=None, direction=None, tolerance=None) -> tuple[NurbsCurve, WrapReport]
```
`curve`, drawn flat (its x, y; its z a height off the face), laid onto face `face`, beside a `WrapReport`. Without a `plane` the mapping is **length-true**: the face's own development — where `Solid.unroll()` lays the face alone — inverted, so lengths along the face are kept and the wrapped curve unrolls back to itself (exact on planes, cylinders and cones; a developable spline through unroll's grid; a face that is not developable takes a best fit, its squish inverted, the stretch reported). `anchor` moves the flat origin to that point's place on the face. With a `plane` (a `Frame`) the mapping is **projected**: each flat point is the plane's, carried along `direction` (`None`: the plane's normal) onto the face. An anchor with a plane, a face past the end, or a whole closed face (nothing to lay flat from) raises `BuildError`.

```python
solid.wrap_profiles(face: int, profiles: 'Profile | Iterable[Profile]', *, anchor=None, plane=None, direction=None, tolerance=None) -> tuple[Solid, WrapReport]
```
`profiles`, drawn flat, laid onto face `face` as one sheet — a face a profile, on the face's surface — mapped as `Solid.wrap_curve()` maps, beside a `WrapReport`.

```python
solid.scribe(face: int, curves: 'NurbsCurve | Iterable[NurbsCurve]', *, anchor=None, plane=None, direction=None, tolerance=None) -> tuple[Solid, WrapReport]
```
This body with face `face` split along `curves`, drawn flat and laid onto it as `Solid.wrap_curve()` lays them, beside a `WrapReport`: each must close on itself or cross the face from edge to edge. The volume is unchanged.

```python
solid.emboss(face: int, profiles: 'Profile | Iterable[Profile]', height: float, *, draft=0.0, anchor=None, plane=None, direction=None, tolerance=None) -> tuple[Solid, EmbossReport]
```
This body with `profiles` (text too: `Profile.text()`'s) embossed onto face `face`, laid on as `Solid.wrap_curve()` lays curves: raised `height` along the face's outward normal and joined, or recessed (`height` below 0) and cut, the walls leaning in toward the far end by `draft` radians (0 to 60 degrees) so the profile itself is kept where they meet the face. One boolean, beside an `EmbossReport`. A height of zero, a draft out of range, or a tool that changes nothing raises `BuildError`.

```python
solid.emboss_tool(face: int, profiles: 'Profile | Iterable[Profile]', height: float, *, draft=0.0, anchor=None, plane=None, direction=None, tolerance=None) -> tuple[Solid, WrapReport]
```
The tool `Solid.emboss()` joins or cuts, from the same arguments, beside a `WrapReport`.

```python
solid.indent(tool: 'Solid', clearance: float, thickness: float, *, direction=None, tolerance=None) -> tuple[Solid, IndentReport]
```
This body indented by `tool`: the tool offset by `clearance` cut out and, where the tool pushes through, a wall `thickness` thick following it joined on the far side (the tool offset by `clearance + thickness`, its pieces outside this body but the one the tool comes in through), pressed along `direction` (`None`: from the tool's centre to this body's), beside an `IndentReport`. A clearance below 0, a thickness not positive, a tool that does not offset (the offset's own reason quoted) or one that misses raises `BuildError`.

```python
solid.hole_stack(points: 'Point3 | Iterable[Point3]', near: 'Iterable[HoleElement]', far: 'Iterable[HoleElement]' = (), *, direction=None, extent='through', depth=None, face=None, tip_angle=math.radians(118), tolerance=None) -> tuple[Solid, StackReport]
```
This body drilled at `points` with an advanced hole, beside a `StackReport`: the `near` `HoleElement`s from the point along the axis, the `far` ones back from where the axis last leaves the material — counterbores, clearance and plain bores, countersinks, tapers, tapped bores and pipe taps (a pipe thread's size taps a tapered bore with a tapered thread). The near stack's last element may leave its depth open, running on to the far stack or the hole's end. `direction`, `extent`, `depth`, `face` and `tip_angle` as `Solid.hole()`'s; a far stack needs a hole that goes through. Stacks that overlap, a far stack on a blind hole, an element out of range, and `Solid.hole()`'s refusals raises `BuildError`.

```python
solid.hole_stack_tool(points: 'Point3 | Iterable[Point3]', near: 'Iterable[HoleElement]', far: 'Iterable[HoleElement]' = (), *, direction=None, extent='through', depth=None, face=None, tip_angle=math.radians(118), tolerance=None) -> Solid
```
The tool `Solid.hole_stack()` cuts with, from the same arguments: one lump a point, modelled threads joined in.

```python
solid.rib(curve: 'NurbsCurve', plane: FrameLike, thickness: float, *, side='both', toward=None, tolerance=None) -> Solid
```
This body with a rib along `curve`, an open `NurbsCurve` lying in `plane` (a `Frame`): the region of the plane between the curve and the body on the `toward` side (a direction in the plane; `None`: toward the body's nearest point), the curve's ends carried on along their tangents until they meet the body, thickened `thickness` along the plane's normal — `side` `"both"` (half each side), `"front"` (+z) or `"back"` (-z) — and joined in one boolean (OCCT's linear form). An unknown `side`, a curve closed or not in the plane, a thickness not positive, a slab that meets nothing, or a region not closed by the body raises `BuildError`.

```python
solid.rib_tool(curve: 'NurbsCurve', plane: FrameLike, thickness: float, *, side='both', toward=None, tolerance=None) -> Solid
```
The slab `Solid.rib()` joins, alone, from the same arguments.

```python
solid.rib_revolved(curve: 'NurbsCurve', axis_point: Point3, axis_direction: Point3, angle: float, *, toward=None, tolerance=None) -> Solid
```
This body with a revolved rib: the region `Solid.rib()` would fill, drawn in the plane holding the axis (through `axis_point` along `axis_direction`) and `curve` (an open `NurbsCurve` in that plane), clipped to the curve's side of the axis and swung `angle` radians about it, symmetric about the curve's plane, then joined in one boolean. `toward` as `Solid.rib()`'s. An angle not in (0, 2 pi), a zero axis direction, a curve closed or not in one plane with the axis, a slab that meets nothing, or a region not closed by the body raises `BuildError`.

```python
solid.rib_revolved_tool(curve: 'NurbsCurve', axis_point: Point3, axis_direction: Point3, angle: float, *, toward=None, tolerance=None) -> Solid
```
The solid `Solid.rib_revolved()` joins, alone, from the same arguments.

```python
solid.web(curves: 'NurbsCurve | Iterable[NurbsCurve]', plane: FrameLike, thickness: float, *, side='both', depth=None, both_ways=False, tolerance=None) -> Solid
```
This body with a web along each of `curves` (one open `NurbsCurve` or several, in `plane`): each offset in the plane to `thickness` — `side` `"both"`, `"left"` or `"right"` of the curve's run, the plane's normal up — its ends carried along their tangents to the body, its walls run along the plane's normal until they meet the body (`depth` `None`) or for `depth`, one way (the normal's) or both when `both_ways`. All the webs are one tool and one join; crossing curves make a network. An unknown `side`, no curves, one closed or not in the plane, a thickness not positive, or walls that meet nothing or are not closed by the body raises `BuildError`.

```python
solid.web_tool(curves: 'NurbsCurve | Iterable[NurbsCurve]', plane: FrameLike, thickness: float, *, side='both', depth=None, both_ways=False, tolerance=None) -> Solid
```
The walls `Solid.web()` joins, alone, from the same arguments.

```python
solid.recess(outline: 'NurbsCurve', depth: float, draft: float = 0.0, fillet: float = 0.0, pane: bool = True, tolerance: 'float | None' = 0.05) -> tuple[Solid, tuple[int, int, int, int]]
```
This sheet with an opening recessed into it along `outline` — a window, a lamp, a grille or an air intake set into a panel — beside how many of the result's faces are each part's: the sheet's, the fillet's, the walls' and the pane's, the faces in that order. `outline` is a closed `NurbsCurve` on the sheet (one face, or several joined by `Solid.join_sheets()`); each of its points is found on the sheet, so a curve drawn a little off it recesses cleanly. The sheet is cut along it and walls run back `depth` along the sheet's own normal at every point of the rim — not along one view, so an opening set into a panel that rolls over from side to roof still runs straight in — behind the face (against its normal; negative: in front), leaning in toward the opening by `draft` radians (negative: out) and meeting on the mitre at the outline's corners. `fillet` above 0 rounds the rim between the sheet and the walls with a ball of that radius; `pane` closes the back with one patch whose four sides end where the outline turns most — a rectangle's corners, the middle of a rounded rectangle's corner arcs — so it does not twist. Every piece is sewn to the next: only the sheet's own boundary is left naked, and the walls' foot where there is no pane. An outline that is not closed, a corner with a fillet, or a fillet deeper than the walls raises `BuildError`.

```python
solid.health(tolerance: 'float | None' = None, mesh: bool = False) -> HealthReport
```
What is wrong with this solid, as a `HealthReport`: the free edges and the wires they chain into, each with its nearest partner and the gap to it; the features below `tolerance`; the loose edges; and what sewing would join and leave. Nothing moves. `tolerance` is an absolute length, as Rhino's model tolerance is, by default `1e-4` times the diagonal; a NaN, infinite, zero or negative one takes the default, and the report shows what was used. A partner is the nearest free edge other than a neighbour on the wire, so a rim reads as a gap the size of the part; `shared_ends` 2 is what `Solid.join_sheets()` joins. `mesh=True` also meshes the solid and reports where the mesh cracks; an open body's crack census is empty by design (not asked), and cracks are only counted on a closed body. Loose edges are compared against the larger of the tolerance recorded and the one given. A solid that cannot be read raises `BuildError`.

```python
solid.heal(tolerance: 'float | None' = None, edges: bool = True, faces: bool = True, holes: bool = True) -> tuple[Solid, HealReport]
```
This solid with its small features removed, beside a `HealReport` of what was done and left, as a new `Solid`; this one is left as it was. It heals what `Solid.health()` lists as small at the same `tolerance`, so `health` first tells what it will do.

Each kind's fix: a short edge's two ends are merged into one vertex and the edge dropped; a collapsed edge (a trim collapsed to a point where its surface is not singular) is dropped; a sliver face's short ends are merged, then the face is dropped and its two long sides sewn into one edge; a tiny face's corners are merged into one vertex and the face is dropped with its edges; a small hole (an inner loop whose edges are all free: a pinhole in an open sheet) is dropped from its face. A hole with walls (a bore) is not a small hole, and a tiny body is listed but never removed.

Everything is a vertex merge no wider than `tolerance`: a cluster of vertices that spans more, measured by every trim end at them, is refused (`chain`), so a run of short edges cannot swallow a long one, nor a loosely written corner move an end further. No edit moves a trim further than `tolerance`: a trim end on a surface pole keeps its uv, an end sent further is left, and a curve edit that would move further is discarded and only the vertex moves. A stack of slivers whose outer faces part by more than `tolerance` is not sewn across (`neighbours_part`). Each edge that moved records how far as its `Solid.edge_tolerance()`, as sewing records a gap; an end that could not move records how far it was left from the merged vertex.

A guard compares the result's health with this solid's. If it is worse — less closed, more free or non-manifold edges, or no faces left — healing retries with the face pass off; if that is still worse, this solid comes back as it was. `guarded` is set whenever the guard refused a fix. So a lone sliver sheet comes back as a face of two trims: its short ends merged, the sliver refused.

`edges`, `faces` and `holes` switch each kind of fix; a kind switched off is refused as `toggled`. `tolerance` `None`, NaN, infinite, zero or negative takes the default, `1e-4` times the diagonal; the report shows what was used. In the browser the reader module's `Scene.healed` returns the report only: heal the body through the blacksmith module's `Solid.heal`. A solid that cannot be read raises `BuildError`.

```python
solid.edge_tolerance(edge: int) -> float | None
```
How far edge `edge` (a brep edge id, as a `HealFix` or `FreeEdge` names one) may lie off its curve: 0 for an exact edge, the distance healing or sewing moved it where that is recorded, `None` when no trim names the id (an edge healing removed). A solid that cannot be read raises `BuildError`.

```python
solid.recognize(tolerance: 'float | None' = None) -> tuple[Solid, RecognizeReport]
```
This solid with its free-form surfaces and edge curves given their analytic kind, beside a `RecognizeReport` of what was taken and left, as a new `Solid`; this one is left as it was. A NURBS, revolved, extruded or swept surface that is a plane, cylinder, cone, sphere or torus within `tolerance` of every sample of its faces and every point of their edges becomes exactly that; an edge curve that is a line, circle or ellipse within it likewise, over the same stretch run the same way. So a file that stored its analytic faces as NURBS — a `.3dm` above all, and many STEP and SAT exports — comes back as it was made, and verbs that read a face's kind (a hole's axis, a fillet's radius) work on it.

Faces and edges keep their numbers, so a face or edge picked before is the same one after. The faces of one surface are taken together or not at all. A face given only by trims in its old surface's parameters (`.3dm`, IGES) is lifted to space edges first. Volume and area move by no more than the tolerance allows. Opening a file can do this for every body it hands out: the reader's open options take a recognize tolerance, off by default, and a `heal` pipeline — the JSON steps the kernel's `Solid.process` takes — run after it.

`tolerance` `None`, NaN, infinite, zero or negative takes the default, `1e-6` of the body's extent; the report shows what was used. Not the file's declared tolerance: at a STEP file's usual 0.01, a fillet's blend reads as a torus and the body's area moves by parts in a thousand. In the browser the reader module's `Scene.recognized` returns the report only: recognise the body through the blacksmith module's `Solid.recognize`. A solid that cannot be read raises `BuildError`.

```python
solid.tolerances: Tolerances  (property)
```
What this solid declares about its own precision, as `Tolerances`: read from its file, inherited through every verb from the loosest of its inputs, or set by `Solid.with_tolerances()`; none in a field nothing declared. A verb given no tolerance works at `effective_tolerance`, which takes it into account.

```python
solid.with_tolerances(absolute: 'float | None' = None, angular: 'float | None' = None) -> Solid
```
A new solid: this one declaring `absolute` (a length) and `angular` (radians) instead of what it declared, its name, paint and marks kept. None or 0 declares nothing for that field; a negative or infinite value raises `BuildError`.

```python
solid.checksum() -> int
```
The solid's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its geometry and topology — every surface, curve, trim, loop and face, in order --, the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. An unsigned 64-bit integer where the language has one; Java's `long` and Godot's `int` hold the same bits, Node a `BigInt`. Compare across languages as 16 hex digits. Its name, colours, ids, attributes, part properties and declared tolerances are not geometry and leave it alone; a document saved and loaded again builds solids with the same checksums.

```python
solid.memory_estimate() -> int
```
About how many bytes the solid holds (Rhino's `MemoryEstimate`): the solid, its whole brep — counted in full even where a copy shares it, as each Rhino object counts its own — its name and ids, and its cached mesh and edge table once a query has filled them.

```python
solid.vertex_tolerance(point: Point3) -> float | None
```
How loose this solid's vertex at `point` is, where its producer said (an OCCT `.brep` records one per vertex): the tolerance of the nearest recorded vertex within its own tolerance of `point`. None where none is recorded there.

```python
solid.reset_tolerances() -> Solid
```
A new solid: this one with every edge's and vertex's tolerance worked out from its geometry — ACIS's `api_update_tolerance`, SOLIDWORKS' `ResetEdgeTolerances`. An edge's is the worst of its `Solid.edge_deviations()` rows (how far its curve and its faces' trims part), a vertex's the largest of its edges' and of its gaps to their curve ends; an edge that meets its trims to rounding noise (1e-9 of the extent) is exact and records nothing. Read the result with `Solid.is_tolerant()` and `Solid.edge_tolerance()`.

```python
solid.is_tolerant(edge: 'Edge | int', threshold: float = 0.0) -> bool
```
Whether edge `edge` (the index `Solid.edge_rows` uses) carries a recorded tolerance above `threshold` — 0 or less: the solid's `effective_tolerance`. An edge with no record is exact. Recorded tolerances come from readers and repairs; `Solid.reset_tolerances()` works them out afresh. An edge past the end raises `BuildError`.

```python
solid.push_pull(face: int | Iterable[int], distance: float, tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> Solid
```
Face `face` pushed out by `distance` along its outward normal — pulled in, negative — as a face extrude does it: the prism over it joined on (cut out) at `tolerance`, and the flush faces merged, so a box's top raised is one taller box of six faces rather than a box and a prism with every side wall split at the seam. A face on a cylinder, a cone, a sphere or a torus moves out along its normal instead, as a press-pull does: the surface a step out — a boss fatter, a bore or a countersink narrower, a dome fuller — with the flat faces beside it carried along in their own planes. Any other curved face is refused, as is a curved face with anything but a plane it can follow beside it, reaching a cone's apex, pushed to its axis or centre, off a plane beside it or run into another edge. A flat face keeps its own colour where it now lies.

Several faces push together, as a press-pull on a selection: each by its own rule, one after another in the order given, each found again after the pushes before it renumbered the faces — a box's top and a side pushed 5 is the box 5 taller and 5 wider, a boss's top and wall the boss taller and fatter. A face on the same curved surface as one before it, and joined to it, moved with that one and is not pushed twice. No faces, or a face an earlier push took away, raises `BuildError`.

`face` is a face index or a list of them.

```python
solid.refillet(face: int, radius: float, tolerance: 'float | None' = 1e-06) -> Solid
```
The round `face` belongs to — a fillet's bands, balls and rim bands joined to that face — made again at `radius`, as a press-pull on a fillet face: taken back to the sharp edges it replaced, and those rounded again, so the round is the one `Solid.fillet()` makes at that radius. Rounds of straight edges between planes (their ends square corners, mitres, balls, or a cylinder, cone or sphere the edge runs into — a D-cut shaft's top edge, a rib's into a boss) and of circular rims between a plane and a cylinder or cone (a boss's foot, a bore's mouth, a counterbore's step); a face that is not one, or a radius that does not fit, raises `BuildError`.

```python
solid.unfillet(face: int) -> Solid
```
The round `face` belongs to taken off, the faces beside it made sharp again, meeting on the edges the round replaced — the delete of a fillet face. The same rounds as `Solid.refillet()`.

```python
solid.reorder_blends(first: int, second: int, tolerance: 'float | None' = None) -> Solid
```
Two rounds made again in the other order, as NX's reorder blends: `first` a face of the round made first, `second` one of the round made after it. Both are taken back as `Solid.unfillet()` takes a round back and their edges rounded again at their own radii, `second`'s first. `tolerance` 0 or `None` is the solid's effective tolerance. The same round twice, a face that is not a round `Solid.unfillet()` takes back, or two rounds crossing at a corner raises `BuildError`.

```python
solid.rechamfer(face: int, distance: float, tolerance: 'float | None' = 1e-06) -> Solid
```
The chamfer `face` belongs to — its bevels (flat between two planes, cones round rims) and the corner triangles joined to that face — cut again at `distance`, as a press-pull on a chamfer face: taken back to the sharp edges it cut, and those bevelled again, so the chamfer is the one `Solid.chamfer()` cuts at that distance. A flat bevel's ends may run into a cylinder, cone or sphere, as a round's may. A face that is not a chamfer's bevel, or a distance that does not fit, raises `BuildError`.

```python
solid.unchamfer(face: int) -> Solid
```
The chamfer `face` belongs to taken off, the faces beside it made sharp again — the delete of a chamfer face. The same chamfers as `Solid.rechamfer()`.

```python
solid.face_round_radius(face: int) -> float
```
The radius of the round `face` belongs to — one `Solid.unfillet()` can take back — or 0 where it is none: only the cylinders, spheres and tori a fillet made are asked. A face the solid does not have raises `BuildError`.

```python
solid.face_chamfer_distance(face: int) -> float
```
The distance of the chamfer `face` belongs to — one `Solid.unchamfer()` can take back — or 0 where it is none: only the planes and cones a chamfer made are asked. A face the solid does not have raises `BuildError`.

```python
solid.merge_flush() -> Solid
```
This solid with its flush faces merged: flat faces on one plane, facing one way and meeting along their edges — the seams `Solid.join()` leaves where two parts are flush — made one face, and the vertices left mid-way along a straight edge taken out.

```python
solid.split(tool: 'Solid', tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> list[Solid]
```
This solid split by `tool` into bodies — returned as a list: a closed `tool` gives the parts outside it, then the parts inside; a flat sheet (a `Solid.face()`) splits by the whole plane it lies on. Each connected part is a body of its own, so a U cut across both arms is three. The new faces are pieces of the tool's, the colours carried over. A tool that does not cross the solid, or a curved sheet (that is `Solid.split_by_sheet()`'s), raises `BuildError`. `tolerance` and `progress` as for `Solid.join()`.

On a tracked solid each body's faces name this solid as operand 0 and the tool as 1, as the split made them ({{Solid.face_origins}}, {{Solid.history}}).

```python
solid.split_by_plane(plane: FrameLike, tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> list[Solid]
```
This solid split by the plane through `plane`'s origin, square to its z (a frame): the bodies in front of it first, then those behind.

On a tracked solid each body's faces name this solid as operand 0: a face cut in two is a piece in each body, one of them keeping its id; the cut faces are generated.

```python
solid.split_by_profile(profile: 'Profile', frame: FrameLike, tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> list[Solid]
```
This solid split by the closed `Profile` `profile` drawn on `frame`, pushed straight through it along the frame's z both ways — a split by a sketch profile: the bodies outside the profile first, then those inside. Where the plane lies along z does not matter, only the outline across it: a circle cores a sphere wherever it is drawn above it. The new faces are the profile's walls exactly. A profile that misses the solid, takes all of it or encloses nothing raises `BuildError`. `tolerance` and `progress` as for `Solid.join()`.

```python
solid.split_by_sheet(sheet: 'Solid', extend: bool = False, tolerance: 'float | None' = 0.0) -> list[Solid]
```
This solid split by the open `sheet` — flat or curved, one face or several joined — into every piece it cuts it into, returned as a list: the new faces are pieces of the sheet's, every new edge the exact crossing of the two surfaces, and faces keep the colours of the faces they are pieces of. With `extend` a one-face sheet is first run on past this solid — its surface continued past its edges, curvature-continuously — so a sheet that stops short still cuts through; without it a sheet that stops inside the solid cuts only where it goes all the way through. The pieces are checked closed and their volumes summed to the solid's. A body that is not closed, a tool that is not an open sheet, a sheet that cuts nothing through (it misses, only touches, or stops inside — the message says to pass `extend`), or a tool face lying on a face of the solid raises `BuildError`. `tolerance` 0: the inputs' effective tolerance.

```python
solid.split_faces_by_sheet(tool: 'Solid', tolerance: 'float | None' = 0.0) -> Solid
```
This body with its faces split where `tool` — an open sheet, flat or curved, or a closed body — crosses them, nothing taken away: still one body, closed if it was and its volume unchanged, with more faces, every new edge the exact crossing. A stretch the tool leaves hanging inside a face is not laid. Both pieces of a split face keep its colour and attributes; the first keeps its id. A tool that crosses no face all the way through, or a tool face lying on a face, raises `BuildError`.

```python
solid.split_faces_by_plane(plane: FrameLike, tolerance: 'float | None' = 0.0) -> Solid
```
This body with its faces split along the plane through `plane`'s origin square to its z (a `Frame`), nothing taken away — as `Solid.split_faces_by_sheet()`. A plane that crosses no face raises `BuildError`.

```python
solid.imprint_bodies(other: 'Solid', tolerance: 'float | None' = 0.0) -> tuple[Solid, Solid]
```
This body and `other` imprinted on each other, neither fused into the other: each one's faces split where the other crosses them, each still the body it was — closed if it was, its volume unchanged — the two with matching edges along every crossing, ready for a mesher or a contact model that wants them to agree. Solids and sheets alike. This body first, then `other`. Bodies that do not cross, or faces lying on one another, raises `BuildError`.

```python
solid.lumps() -> list[Solid]
```
This solid's connected bodies, each a solid of its own — faces sharing an edge are one body — in the order of their first faces. One body comes back as itself; a boolean that leaves two parts gives two.

A body is some of this solid's faces, not a solid made from it: each face and edge keeps its id and its origins as this solid has them.

```python
solid.merge(other: 'Solid', tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> Solid
```
This solid and `other` as one body that keeps every piece — a union that keeps the inside pieces, as Rhino's `MergeBreps`: every face of both, split where they cross, the walls they share stored once. Its `Solid.regions()` are this solid less `other`, the two together and `other` less this one, those that are not empty; one solid inside the other gives the outer one with a void and the inner one, two solids apart give both. Faces keep the colours of the faces they are pieces of.

**The body is non-manifold**: where a wall between two cells meets the outside, an edge has three or four faces. The verbs that need a manifold solid — `Solid.join()`, `Solid.cut()`, `Solid.common()`, the splits and trims, `Solid.fillet()`, `Solid.chamfer()`, `Solid.shell()`, `Solid.thicken()`, `Solid.mass()` and the STEP writer — refuse it and name the way out: take each cell with `Solid.region_solid()`.

**Built exactly, on the exact boolean route**: both solids closed, every face a plane, cylinder, cone, sphere or torus. A face of any other kind raises `BuildError`, naming it; so do walls of the two lying on one another in part (two boxes sharing part of a side, equal solids) — a case the exact route does not take yet, refused in words, with no mesh fallback. `tolerance` (0.05 by default) is the resolution the sections are found to; `progress` as for `Solid.join()`.

```python
solid.draft(faces: 'int | Iterable[int]', plane: FrameLike, angle: float, tolerance: 'float | None' = None, progress: Progress = None, *, cancel=None) -> Solid
```
Faces `faces` drafted to `angle` (radians) against the pull direction `plane`'s z, about the neutral plane through `plane`'s origin square to it — OCCT's `BRepOffsetAPI_DraftAngle`, Fusion's Draft. `angle` is each face's new draft angle, absolute, in (-pi/2, pi/2): `asin(n . d)`, `n` the face's outward normal and `d` the pull, so it is **positive where the face looks partly along the pull** — an outer wall narrowing towards `+z`, a hole widening. A plane turns about the line where it crosses the neutral plane, which stays where it was; a cylinder along the pull becomes the cone through the circle it cuts there (a cone along the pull the same from its own circle). The faces beside a drafted one follow it, every vertex moving onto the drafted faces and the planes it lay on, a vertex in the neutral plane not at all; the faces keep their order, colours and marks. A face parallel to the neutral plane, a cylinder across the pull, a sphere, torus or free-form face, a curved neighbour not drafted with it, a hole through a drafted plane, a face that closes up at the angle asked, or a result that does not close raises `BuildError`. `tolerance` and `progress` as for `Solid.join()`.

```python
solid.draft_two_sided(faces: 'int | Iterable[int]', plane: FrameLike, above: float, below: float, tolerance: 'float | None' = None, progress: Progress = None, *, cancel=None) -> Solid
```
Faces `faces` drafted both ways from the neutral plane `plane` — a parting line: above it (along its z) to `above` against `+z`, below it to `below` against `-z`, so for positive angles both halves narrow away from the plane; `above == below` is Fusion's symmetric draft. A face wholly on one side is drafted as `Solid.draft()` drafts it; otherwise the solid is split by the plane, each side drafted, and the halves joined back on their cut faces, the faces the plane cut in two made one again. The faces come back in the join's order, each keeping its colour, a drafted half its face's. What `Solid.draft()` refuses raises `BuildError` here too.

```python
solid.body_draft(edges: 'Iterable[Edge | int]', pull: Point3, above: float, below: float, tolerance: 'float | None' = None) -> Solid
```
The whole body drafted about a planar parting line — Onshape's `opBodyDraft`: the parting `edges` must lie in one plane square to `pull`; every wall — every face but the planes square to the pull — is turned about that plane, those above it (along `+pull`) to `above` against `+pull` and those below to `below` against `-pull` (radians), so for positive angles both sides narrow away from the parting line. A parting line round the body's bottom drafts every wall one way, to `above`. Walls may be planes, and cylinders and cones along the pull, as `Solid.draft_two_sided()` drafts them. No parting edges, an edge out of range, parting edges not in one plane square to the pull (a stepped or slanted parting line, which is not drafted), a pull zero or not finite, an angle outside (-pi/2, pi/2), or a wall that is a sphere, torus or free-form surface or a cylinder or cone across the pull (named by its face) raises `BuildError`.

```python
solid.draft_angle_at(face: int, point: Point3, pull: Point3) -> DraftPoint
```
The point of face `face` nearest `point` and the draft angle there against the pull direction `pull` (normalised), as a `DraftPoint` — Rhino's `BrepFace.DraftAnglePoint`. The angle is `Solid.draft()`'s, `asin(n . d)`: +pi/2 a top, 0 a wall along the pull, -pi/2 a bottom; a point on the face's boundary reads the face's own normal there, not the mean of the faces meeting. A face index out of range, a point not finite, or a pull zero or not finite raises `BuildError`.

```python
solid.draft_analysis(pull: Point3, threshold: float = math.radians(1), tolerance: 'float | None' = None) -> list[FaceDraft]
```
Every face's draft against `pull` (normalised), one `FaceDraft` per face in face order — Fusion's draft analysis. The body is meshed at `tolerance` (none: the effective one); each triangle's angle is read exactly at its centre and its area banded by `threshold` (radians, in `[0, pi/2)`, 1 degree by default) into positive, negative and vertical; a triangle drafting either way casts a ray along the way it releases, and one that meets the body is undercut — a ledge under an overhang. A pull zero or not finite, a threshold out of range, or a negative tolerance raises `BuildError`.

```python
Solid.sheet_base(profile: Profile, rule: 'SheetRule', frame: 'FrameLike | None' = None, tolerance: 'float | None' = None) -> Solid
```
The base flange: `profile` as a flat sheet under `frame` (none: the world's xy), its top in the frame's plane and the sheet the `SheetRule`'s thickness below it — Fusion's Flange from a sketch, Inventor's Face. A rule out of range raises `BuildError`.

```python
Solid.sheet_contour(path: 'Iterable[Point2]', width: float, rule: 'SheetRule', frame: 'FrameLike | None' = None, tolerance: 'float | None' = None) -> Solid
```
A contour flange: the open path `path` (points in `frame`'s plane, the sheet seen edge on) swept `width` along the frame's z, each corner a bend of the rule's radius. A path of fewer than two points, a corner too tight for the bend, or a width not positive raises `BuildError`.

```python
Solid.sheet_lofted_flange(a: 'Iterable[Point3]', b: 'Iterable[Point3]', rule: 'SheetRule', tolerance: 'float | None' = None) -> Solid
```
A lofted flange between the open polylines `a` and `b` (points, at least two each), the sheet's top face — Fusion's Lofted Flange, press-brake style: the strip between them is cut into facets (neighbours in one plane merged), every crease a bend of the rule's radius, so the part reads and unfolds like any other. Sample an arc into as many points as facets wanted (a square-to-round is a square's sides and a sampled circle). The sheet lies under the facets' normal, along `a` crossed with towards `b`: reverse both to put it on the other side. Each facet is cut back by its bends' set-backs and each bend zone ends square a little inside its facets, so the outline steps in at each end of a crease. Fewer than two points, a repeated point, a facet with no area, or a facet its bends' set-backs leave nothing of (fewer facets or a smaller radius) raises `BuildError`.

```python
solid.sheet_flange(edges: 'Iterable[Edge | int]', angle: float, length: float, rule: 'SheetRule', offsets: 'tuple[float, float] | None' = None, tolerance: 'float | None' = None) -> Solid
```
Edge flanges on `edges` (edges of a broad face of a sheet body), each turned `angle` radians (> 0 up, towards the side the edge's face looks) and `length` high outside, bent at the rule's radius. `offsets` none for flanges the full length of their edges, else how far in each starts from its edge's two ends, the rule's bend relief cut there. Two flanges meeting at a corner are mitred with the rule's gap. An edge not on a broad face's rim, a body that is not sheet metal, an angle out of range or a length shorter than the bend raises `BuildError`.

```python
solid.sheet_hem(edges: 'Iterable[Edge | int]', kind: str, length: float, rule: 'SheetRule', gap: float = 0.0, angle: float = 0.0, tolerance: 'float | None' = None) -> Solid
```
Hems on `edges`: `kind` `flat` (the lip folded flat on the sheet), `open` (folded back with a gap), `rolled` (rolled round through `angle`, 0: 1.5 pi), `teardrop`, `rope` (curled round a rod `gap` across until it comes back down to the sheet) or `double` (folded twice and pressed flat, three layers); `length` the lip (a rope hem has none), `gap` the gap inside (0: the thickness). What `Solid.sheet_flange()` refuses raises `BuildError` here too.

```python
solid.sheet_fold(face: int, line: 'tuple[Point3, Point3]', angle: float, rule: 'SheetRule', tolerance: 'float | None' = None) -> Solid
```
A bend on the line through the two points `line` across the flat broad face `face`: the material on the line's left, seen from the face's outside, turned `angle` radians — Fusion's Bend. A face that is not a flat broad face, a line that does not cross it, or a fold through another bend raises `BuildError`.

```python
solid.sheet_rip(edges: 'Iterable[Edge | int]', gap: float = 0.0, tolerance: 'float | None' = None) -> Solid
```
Rips along `edges` (sharp edges between two walls of a shelled solid): a slot `gap` wide (0: a tenth of the wall) through the wall, so `Solid.sheet_convert()` can lay a closed box flat.

```python
solid.sheet_convert(fixed_face: int, rule: 'SheetRule', tolerance: 'float | None' = None) -> Solid
```
A shelled solid of constant thickness made sheet metal from `fixed_face`: every sharp edge between two flat broad faces becomes a bend of the rule's radius, the outside kept — Fusion's Convert to Sheet Metal. A solid not of one thickness, or a closed loop of walls that needs a rip first, raises `BuildError`.

```python
solid.sheet_corner_relief(rule: 'SheetRule', tolerance: 'float | None' = None) -> Solid
```
The rule's corner relief (`square`, `round` or `tear`, its size) cut at every corner where two bend zones end close together.

```python
solid.sheet_rip_points(face: int, a: 'Point3', b: 'Point3', gap: float = 0.0, tolerance: 'float | None' = None) -> Solid
```
A rip from point `a` to point `b` on the flat broad face `face` — Fusion's point-to-point rip: a slot `gap` wide (0: a tenth of the thickness) cut through that wall only. An end on the face's outline breaks through it; an end inside the face stops there, a slit. Works on any body of one thickness, folded or not. A face that is not a flat broad face, or a point off it, raises `BuildError`.

```python
solid.sheet_rip_face(face: int, tolerance: 'float | None' = None) -> Solid
```
The wall under the broad face `face` (flat or a bend) removed through the thickness — Fusion's face rip: a closed box opened, a bend ripped out between its two walls. A face that is not a broad face, or a rip that leaves nothing, raises `BuildError`.

```python
solid.sheet_join(edge_a: 'Edge | int', edge_b: 'Edge | int', rule: 'SheetRule', tolerance: 'float | None' = None) -> Solid
```
Two walls joined by a bend of the rule's radius — Fusion's Join by Bend. `edge_a` and `edge_b` are outline edges where each wall's broad face meets its square end, parallel and of one extent: each wall runs on to the other's far face, which makes one sharp corner with the outer faces meeting on the mould line, and the corner is bent, both legs kept to that line. Walls in one plane facing each other are joined flat. Two parts are `Solid.join()`ed into one body first. Edges that are not wall ends, not parallel or of different extent, walls that overlap or lie parallel in two planes, or a rule thickness not the walls', raises `BuildError`.

```python
solid.sheet_fillet(edges: 'Iterable[Edge | int]', radius: float, rule: 'SheetRule', tolerance: 'float | None' = None) -> Solid
```
Rounds of `radius` on thickness edges (straight edges across the sheet where two of its sides meet, at a corner of the outline, on a flat region) — Fusion's sheet-metal fillet. Each is a corner of the flat pattern: rounded there (cut on a convex corner, filled on a concave one) and the part folded again, so it stays sheet metal and `Solid.flat_pattern()` lays the round flat. An edge that is not a thickness edge, an edge on a bend, or a round that runs past the sides beside it raises `BuildError`.

```python
solid.sheet_chamfer(edges: 'Iterable[Edge | int]', distance: float, rule: 'SheetRule', tolerance: 'float | None' = None) -> Solid
```
Chamfers `distance` along both sides on thickness edges, laid into the flat pattern as `Solid.sheet_fillet()` lays its rounds. What it refuses raises `BuildError` here too.

```python
solid.sheet_jog(face: int, line: 'tuple[Point3, Point3]', offset: float, rule: 'SheetRule', angle: float = 0.0, dimension: str = 'faces', fixed_length: bool = False, tolerance: 'float | None' = None) -> Solid
```
A jog — a Z offset in a wall — on the flat broad face `face` along the line through the two points `line`: the material beyond the line (away from the part's largest face) set `offset` off the wall, towards the side `face` looks to when positive, by two bends of the rule's radius turned `angle` (0: a right angle; at most a right angle) and back. `dimension` says what `offset` measures: `faces` (face to face), `inside` (the clear gap) or `overall` (outside to outside). `fixed_length` keeps the far end where it was (the flat grows by what the jog takes over its advance, `2a(R + KT) + L`); otherwise the flat keeps its length. A bend, a hole or a form in the jog, or an offset less than the two bends need, raises `BuildError`.

```python
solid.sheet_close_corners(rule: 'SheetRule', closure: str = 'butt', faces: 'Iterable[int]' = (), gap: float = 0.0, tolerance: 'float | None' = None) -> Solid
```
Closed corners: where two right-angle flanges off one wall meet square, each flange's wall runs on along its edge to meet the other — `closure` `butt` (each to the other's inner face, less `gap`), `overlap` (the first covers the other's end) or `underlap` (the second covers the first's); `gap` 0 is the rule's miter gap. With no `faces` every such corner is closed, else only the corners of the flanges whose broad faces are listed. The part stays sheet metal and lays flat. No corner to close, or a flange that carries further bends, raises `BuildError`.

```python
solid.sheet_form(face: int, point: 'Point3', direction: 'Point3', kind: str, rule: 'SheetRule', width: float, depth: float, length: float = 0.0, radius: float = 0.0, tolerance: 'float | None' = None) -> Solid
```
A formed feature from the library pressed into the flat broad face `face`, centred at `point`, its length along `direction`: `kind` `louvre` (a hood lanced along one long side), `dimple` (a spherical cap, `width` across), `emboss` (a rounded rectangle, `radius` its corners), `lance` (a bridge lanced along both sides, `radius` its legs' run, 0: the depth) or `rib` (a round bead along a straight run, its ends rounded). `depth` > 0 stands out of the face, < 0 into it. The blank keeps its material, so the part still unfolds: `FlatPattern.forms` lists each form's footprint. A size the sheet cannot make, or a form that crosses a bend, a hole, the outline or another form, raises `BuildError`.

```python
solid.sheet_gusset(face: int, at: float, rule: 'SheetRule', width: float, depth: float, draft: float = 0.0, rounded: bool = False, count: int = 1, spacing: float = 0.0, tolerance: 'float | None' = None) -> Solid
```
Stiffening gussets pressed across the bend whose face is `face` (either of its cylinders): the first `at` along the bend's line, then `count - 1` more every `spacing`. Each is `width` across its foot and pushes the bend's outside corner in by `depth`; its sides lean `draft` (radians), or with `rounded` its crest is a half-round of the width (and takes no draft). The part stays sheet metal: the flat pattern keeps the plain blank, `FlatPattern.forms` outlines each gusset across its bend zone, and the part refolds with them. A face that is not a bend's, a depth that does not push the bend in, a gusset past the bend's end, or one whose legs leave the walls, raises `BuildError`.

```python
solid.sheet_punch(face: int, tool: 'Solid', rule: 'SheetRule', removal: 'Iterable[int]' = (), tolerance: 'float | None' = None) -> Solid
```
A form punched into the flat broad face `face` by the tool body `tool`, standing on that face and pressing out of it (from either side of the sheet): the sheet takes the tool's shape at its thickness, and each of the tool's faces listed in `removal` is cut open. The blank keeps its material, so the part still unfolds and `FlatPattern.forms` lists the form as a `punch`; `FlatPattern.formed_body()` leaves it standing on the flat for a form that does not flatten. A tool that does not touch the face, a removal face out of range, or a form that crosses a bend or the outline, raises `BuildError`.

```python
solid.is_sheet_metal(tolerance: 'float | None' = None) -> bool
```
Whether the body reads as sheet metal: two broad sides of constant thickness, flat faces and cylindrical bends, side faces one thickness wide.

```python
solid.sheet_bend_faces(tolerance: 'float | None' = None) -> list[int]
```
The faces of every bend, two a bend (inner and outer). A body that is not sheet metal raises `BuildError`.

```python
solid.sheet_info(fixed_face: 'int | None' = None, tolerance: 'float | None' = None) -> SheetInfo
```
The body read as sheet metal from `fixed_face` (none: its largest flat broad face), as a `SheetInfo`: its thickness, the face it is laid from, and every bend as a `BendInfo`. A body that is not sheet metal raises `BuildError`.

```python
solid.flat_pattern(fixed_face: int, rule: 'SheetRule', tolerance: 'float | None' = None, bend_table: 'BendTable | None' = None, overrides: 'Iterable[tuple[int, str, float]]' = ()) -> FlatPattern
```
The body unfolded from the flat broad face `fixed_face` under the rule, as a `FlatPattern`: every bend laid flat at its allowance `|angle| (R + K T)` — OCCT has no sheet metal; Fusion's and Inventor's Flat Pattern. With a `bend_table` (a `BendTable`; none: the rule's) each bend is laid at the table's allowance, deduction or K-factor for its thickness, radius and angle, and `overrides` (`(face, kind, value)`: either face of a bend, `allowance`, `deduction` or `k_factor`) set single bends' own. A body that is not sheet metal, a face that is not a flat broad face, a rule thickness not the body's, a flat that overlaps itself, a bend the table does not cover or a value that puts a bend's neutral layer outside the sheet raises `BuildError`.

```python
Solid.fold_flat(profile: Profile, bends: 'Iterable[Bend]', rule: 'SheetRule', frame: 'FrameLike | None' = None, tolerance: 'float | None' = None) -> Solid
```
A flat outline folded: `profile` under `frame` (none: the world's xy), each of `bends` (a `Bend`) a bend — a `FlatPattern`'s outline and fold bends, edited and folded again. A bend line that does not cross the outline, or two bends crossing, raises `BuildError`.

```python
solid.weld_bead(edge: int, size: float) -> tuple[Solid, float]
```
A cosmetic fillet weld along edge `edge`, a concave corner between two faces: a right triangle of leg `size` on each face swept along the edge (a line or a circle), and its length — SOLIDWORKS' weld bead. An edge that is not a concave corner of two faces, a curve neither a line nor a circle, or a size not positive raises `BuildError`.

```python
solid.coincidence_transform(other: 'Solid', tolerance: 'float | None' = None) -> Frame | None
```
The rigid motion carrying this body onto `other`, as a `Frame` (where the world's origin and axes go), or `None` when they are not the same body within `tolerance` (none: a millionth of the larger extent) — SOLIDWORKS' `GetCoincidenceTransform2`. Mass properties are compared first, then the bodies' vertices and edge midpoints registered; a mirror image is not the same body.

```python
solid.unroll(faces: 'Iterable[int] | None' = None, curves: 'Iterable[NurbsCurve]' = (), points: 'Iterable[Point3]' = (), explode: bool = False, tolerance: 'float | None' = None) -> Unrolled
```
Faces `faces` (none: all) laid flat in the xy plane, as an `Unrolled` — Rhino's `Unroller`. Planes, cylinders and cones unroll exactly, any other surface whose Gaussian curvature vanishes within `tolerance` by its own flattening. Faces sharing an edge stay joined unless joined they would overlap (or `explode`), the largest face placed first. `curves` follow onto the flat, in pieces where they cross a cut, and `points` to their spots. A face that is not developable is left out and reported, never stretched. A face out of range, or no developable face, raises `BuildError`.

```python
solid.squish(faces: 'Iterable[int] | None' = None, curves: 'Iterable[NurbsCurve]' = (), points: 'Iterable[Point3]' = (), explode: bool = False, deformation: str = 'free', preserve_boundary: bool = True, tolerance: 'float | None' = None) -> Squished
```
Faces `faces` (none: all) laid flat in the xy plane with the least distortion, developable or not, as a `Squished` — Rhino's `Squisher`, the companion to `Solid.unroll()`. Faces sharing an edge flatten together unless `explode`; a group whose faces are all developable is laid exactly as `Solid.unroll()` lays it, the others are meshed finely and relaxed (a conformal start, then an energy over each triangle's stretch). `deformation` reads from the flat to the shape, as Rhino's: `"free"`, `"stretch_mostly"` and `"stretch_only"` (flat lengths at most their 3D lengths: the pattern stretches to cover the shape), `"compress_mostly"` and `"compress_only"` (at least); *only* holds in every triangle in every direction. `preserve_boundary` (on by default) keeps the outline's length. `curves` follow onto the flat (in pieces where they leave the faces), `points` to their spots. A face out of range, a bad deformation, or faces that close on themselves (a closed surface has no edge to open from) raises `BuildError`.

```python
solid.regions() -> list[Region]
```
The regions of space this solid's faces bound, as `Region` values — Rhino's `GetRegions`, computed on demand from the faces' order round every edge. **Region 0 is the infinite one**, the outside; the finite ones follow in a fixed order, so the same body gives the same list. An ordinary solid has two (the outside, in front of every face, and the inside, behind them), a `Solid.merge()` one per cell, a solid with a cavity three (the cavity is a region of its own).

Each region lists its sides as `FaceSide` values: a face and its `sense`, **+1 where the region is the side the face's normal points to, -1 the other** — a solid's own inside is behind its faces, at -1. Its shells come outer boundary first, then one per void inside it. Faces that leave an edge the same way (tangent along it, to the second order) raises `BuildError`.

```python
solid.region_solid(region: int) -> Solid
```
Finite region `region` (an index into `Solid.regions()`) as a closed solid of its own — Rhino's `BrepRegion.BoundaryBrep`: the faces bounding it, each turned to point out of it, each keeping its colour. A `Solid.merge()`'s cells come out one at a time this way, ready for `Solid.mass()` and the booleans. A closed manifold unless the region touches itself along an edge. Region 0 (the infinite region) or a region past the count raises `BuildError`.

```python
Solid.fill_cells(bodies: 'Iterable[Solid]', points: 'Iterable[Point3] | None' = None, fuse: bool = False, tolerance: 'float | None' = 0.0) -> Solid
```
Solids from bounding sheets — OCCT's `BOPAlgo_MakerVolume`, Fusion's boundary fill with sheets as tools: `bodies` (sheets, and closed solids) cut through one another, each split along where the others meet it, and every closed cell their pieces bound built as a solid. `points` (x, y, z each; none, or empty, for every cell) picks the cells a point lies inside. The cells come side by side in one solid, in cell order, one lump each (`Solid.lumps()`), or — `fuse` — made one, the walls between the picked cells gone. Faces keep the colours and ids of the faces they are pieces of. Built on the exact route, free-form faces included; `tolerance` 0: the inputs' effective tolerance. No bodies, a body that is not a manifold, faces of two bodies lying on one another, bodies that bound no closed cell, or a point in no cell or on a wall raises `BuildError`.

```python
Solid.glue(solids: 'Iterable[Solid]', tolerance: 'float | None' = 0.0) -> Solid
```
`solids` glued into one solid with no boolean run — OCCT's `BOPAlgo_GlueFull` and `LocOpe_Gluer`: every whole face two of them share (the same surface and edges, facing opposite ways, within `tolerance`) dropped from both and its edges joined, every other face kept as it was, keeping its colour. The solids are trusted to touch nowhere else. Fewer than two solids, an open one, solids that share no whole face, a face shared only in part (`Solid.join()` imprints it), or a result that does not close raises `BuildError`.

```python
Solid.compound(solids: 'Iterable[Solid]') -> Solid
```
`solids` side by side as one solid, with no boolean run and nothing compared — OCCT's `TopoDS_Compound` and `BRep_Builder::MakeCompound`: disjoint, touching or overlapping, each keeps its faces, edges and colours, in the solids' order. Its bodies are its `Solid.lumps()` — one per connected body given, two touching face to face staying two — and its volume, area and box are the solids' sums and union. It shows as one item and writes as one: STEP one solid per body in one shape, OCCT `.brep` one solid per body under one compound; `Solid.open()` of a file of several bodies gives their compound. One solid gives a copy. No solids, or a wire body, raises `BuildError`.

```python
Solid.compsolid(solids: 'Iterable[Solid]', tolerance: 'float | None' = 0.0) -> Solid
```
`solids` as one compsolid — OCCT's `TopoDS_CompSolid`: a body whose cells are the solids, each whole face two of them share kept once as the wall between them, every other face as it was. Walk it with `Solid.cell_count()` and `Solid.cell()`; STEP writes it as one solid per cell, and `compsolid` makes the bodies read back one again. The verbs that need a manifold solid refuse it. Refused as `Solid.glue()` is.

```python
solid.cell_count() -> int
```
How many cells this body holds (its finite regions): 1 for an ordinary solid, one per solid of a `Solid.compsolid()`, one per cell of a `Solid.merge()`.

```python
solid.cell(index: int) -> Solid
```
Cell `index` (below `Solid.cell_count()`, in region order) as a closed solid of its own: the faces bounding it, each turned to point out of it and keeping its colour. An index past the count raises `BuildError`.

```python
solid.cells() -> list[Solid]
```
Every cell, as `Solid.cell()` for each index.

```python
solid.curves_boolean(curves: 'Iterable[NurbsCurve]', op: Literal['join', 'cut', 'common'] = 'common', tolerance: 'float | None' = 0.0) -> list[NurbsCurve]
```
The pieces of `curves` (edges, a wire's curves) against this closed solid, by OCCT's rules for a solid and an edge: `common` keeps the pieces inside or on the boundary, `cut` and `join` the pieces outside. Each piece is its curve between two crossings, exactly, the crossings on the faces. An open solid, no curves, an unknown `op`, or nothing kept raises `BuildError`.

```python
solid.make_periodic(period: Point3, first: Point3 = (0.0, 0.0, 0.0), tolerance: 'float | None' = 0.0) -> Solid
```
This solid made periodic — OCCT's `BOPAlgo_MakePeriodic`, trimmed: along x, y and z wherever `period` is above 0, trimmed to one period from `first`; a direction already within its period is not cut. Faces keep their colours. No period above 0, a negative one, an open solid, or a period that leaves nothing raises `BuildError`.

```python
solid.repeat(period: Point3, counts: 'tuple[int, int, int]', tolerance: 'float | None' = 0.0) -> Solid
```
`counts` copies of this solid along x, y and z (the copies in all, the original the first), copy `i` moved by `i` periods: glued where they share whole faces, side by side apart, joined where they overlap — OCCT's `XRepeat`, whose count is the copies added. A count of 0, a direction repeated with no period, or more than 4096 copies raises `BuildError`.

```python
Solid.boolean_many(targets: 'Iterable[Solid]', tools: 'Iterable[Solid]' = (), op: Literal['join', 'cut', 'common'] = 'join', tolerance: 'float | None' = 0.0) -> list[Solid]
```
`targets` combined with `tools` by `op` — join, cut or common — in one kernel call (ACIS's `api_unite`/`api_subtract` on lists, Fusion's participant bodies): a join is one body, every target and tool joined piece by piece (only bodies that come near each other meet in a boolean); a cut or a common one body per target, in order — a cut takes the tools whose boxes reach the target away at once (falling back to one tool at a time), a common keeps what the target shares with every tool. `tolerance` 0: each boolean at the effective tolerance of the bodies it reads, so a large body elsewhere in the list does not coarsen small ones. A body that fails is named in the error with every other failure (`target i: ...`), the bodies that came back freed; no targets, a cut or common with no tools, or an unknown `op` raises `BuildError`.

#### Finishing

```python
solid.edge_rows: list[Edge]  (property)
```
The solid's edges as `Edge` values, copied out: safe to keep, and the plain data to read a curve or its faces from. An edge's index in this list is its id in `Query.edges()` and what `Solid.fillet()` and `Solid.chamfer()` take; to pick edges by what they are, ask a query.

```python
solid.fillet(edges: Iterable[Edge | int], radius: 'float | Sequence[float]', tolerance: 'float | None' = 1e-06, progress: Progress = None, radius_end: 'float | None' = None, *, cancel=None) -> Solid
```
Round the given edges (`Edge` values or their indices) with `radius`. Any manifold edge between planar, analytic or NURBS faces, with any edge curve, is rounded by a ball rolled along the faces' offsets: the fillet a NURBS within `tolerance`, the neighbours trimmed back onto it. An open edge's fillet ends against the one face at each end; a closed edge — a branch pipe's meet with its main, an oblique cut round a cone — runs round. Straight edges between planes, rims about their axis and spline creases between free edges keep their exact blends (cylinders, tori) and corners. `radius_end` runs the radius linearly from `radius` to it in arc length along one crease of edges. A radius too large for a face curving toward the ball, a ball rolling off a face narrower than the fillet, a crease turning from convex to concave, or a corner where an edge of a new kind (neither straight between planes nor a spline crease) meets other picked edges raises `BuildError`.

```python
solid.fillet_law(edges: Iterable[Edge | int], law: 'Sequence[tuple[float, float]]', tolerance: 'float | None' = 1e-06) -> Solid
```
Round a chain of edges (`Edge` values or their indices) with the radius following a law: `law` is the radius at stations along the chain, each `(share, radius)` — the share of the chain's arc length from its start, 0 to 1 — run through smoothly by a monotone cubic, so the radius never swings past its stations, and held flat before the first station and after the last. `[(0, 4), (1, 12)]` grows from 4 at one end to 12 at the other, as a car's shoulder fillet does. The edges must run end to end into one chain, each running on tangent into the next; the chain runs the way the first edge's curve does. Where the faces either side change from one edge to the next they must meet smooth along a seam through the vertex between, and the fillets meet on one shared end there. The edges may be of any kind `Solid.fillet()` rounds: straight, circular, spline or any other curve between planar, analytic or NURBS faces. A closed chain (a rim) takes the law round periodically, the cubic running on from the last station to the first; a station at 1 is the one at 0 and must give the same radius. `tolerance` is the fillet surfaces' fit. A branching chain, edges meeting at an angle, or stations at 0 and 1 apart on a closed chain raises `BuildError`.

```python
solid.fillet_law_expr(edges: Iterable[Edge | int], expression: str, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.fillet_law()` with the radius an expression of `s`, the share of the chain's arc length from its start (0 to 1, the way the chain runs), in the document's expression language: `"=2 + 2 * s"` grows linearly from 2 to 4, `"1.5 + 0.5 * cos(2 * pi * s)"` swells and narrows once round a rim. A leading `=` is optional, angles are radians, and a length written with a unit is read in millimetres; the expression reads no name but `s`. The radius must come out a positive length or number at every share — a law that reaches zero names the share where it does — and on an open chain it runs straight on past either end at its slope there. Round a closed chain the law must come back to itself, its value and slope at `s = 1` those at `s = 0`, or it is refused naming both. The same edges as `Solid.fillet_law()`; a bad expression or anything the fillet itself refuses raises `BuildError`.

```python
solid.fillet_chord(edges: Iterable[Edge | int], chord: float, tolerance: 'float | None' = 1e-06) -> Solid
```
Round the given edges (`Edge` values or their indices) with a rolling ball sized so the chord between its rails — the straight line across the fillet from one face to the other — is `chord` long: Rhino's distance-between-rails rail type, Fusion's chord-length fillet. It reaches every edge `Solid.fillet()` reaches. Straight edges and partial arcs share one radius per call, so edges whose faces meet at different angles raises `BuildError` — round them in calls of their own; a whole rim takes its own radius; along a spline edge between NURBS faces the radius varies so the chord holds, and a crease that folds or flattens raises `BuildError`. A box's edge rounded by chord `c` is the fillet of `c/√2`. `tolerance` is the fillet surfaces' fit.

```python
solid.fillet_shaped(edges: Iterable[Edge | int], radius: float, shape: str = 'circular', rho: float = 0.5, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.fillet()` at `radius` with the cross-section's shape chosen: `circular` (the default, the fillet itself), `conic` — the conic tangent to both faces where the circle would touch them, of `rho` strictly between 0 and 1: a parabola at 0.5, flatter below, fuller above — or `curvature`, a curvature-continuous (G2) section meeting each face at that face's own curvature, so the highlight runs on without a break. It reaches every edge `Solid.fillet()` reaches, the section rolled along the faces' offsets and fitted within `tolerance`. A `rho` outside (0, 1), an unknown shape, or anything the fillet itself refuses raises `BuildError`.

```python
solid.fillet_setback(edges: Iterable[Edge | int], radius: float, setback: float, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.fillet()` at `radius` with every corner set back — SOLIDWORKS's setback fillet, NX's corner setback. Where three or more of the given edges (`Edge` values or their indices) meet at a corner, every shared edge into it picked, each fillet stops `setback` short of the vertex, measured straight from the vertex to the point of the edge it stops at, and ends square across itself; the hole between the fillets' ends and, on each face, a curve from one fillet's rail to the next is filled by one N-sided patch meeting the fillets and the faces tangent, so the corner blends over a longer run than the fillets alone would give it. Edges of any kind, rounded by the rolling ball. `setback` must reach past where the fillets' rails cross at each corner (`radius` on a box's corner) and leave each edge long enough for its fillet; one too short names the least that works. Picked edges meeting no corner are rounded as `Solid.fillet()` rounds them. Anything the fillet itself refuses raises `BuildError`.

```python
solid.fillet_elliptical(edges: Iterable[Edge | int], face: 'int | Query', distance: float, distance_other: float, tolerance: 'float | None' = 1e-06) -> Solid
```
Round the given edges (`Edge` values or their indices) with an elliptical section sized by two set-backs — ACIS's elliptical blend: each edge is cut back `distance` along face `face` (an index; every edge must border it) and `distance_other` along its other face, and the band between those two lines is the ellipse tangent to both faces there, the quarter circle's affine image. Across two perpendicular planes it is exactly the quarter ellipse with semi-axes `distance` and `distance_other` (equal set-backs give the ball's quarter circle); across faces opening at another angle it is the ellipse with those legs as conjugate semi-diameters, flatter than `Solid.fillet_asymmetric()`'s conic. Edges of any kind between any two faces, each rounded on its own, an open one ending against the faces at its ends. Edges meeting at a corner, a set-back that is not positive, or an edge not bordering `face` raises `BuildError`.

```python
solid.fillet_partial(edges: Iterable[Edge | int], radius: float, start_offset: float, end_offset: float, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.fillet()` at `radius` over part of each given edge (`Edge` values or their indices) — NX's stop-short fillet, SOLIDWORKS's partial edge fillet: the ball rolled from `start_offset` past the start of the edge's curve to `end_offset` short of its end, both measured along the edge. A positive offset stops the fillet short of that vertex, ending square across itself against a flat cap between its end section and the edge, which runs on sharp to the vertex; an offset of zero runs the fillet to the vertex as `Solid.fillet()` does, and both zero is the fillet itself. Each edge is rounded on its own, between faces of any kind. A closed edge, a negative offset, or offsets that leave nothing of the edge raises `BuildError`.

```python
solid.fillet_run_out(edges: Iterable[Edge | int], radius: float, start_offset: float, end_offset: float, run_out: float, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.fillet_partial()` with run-out ends — FeatureScript's and Fusion's partial fillet tapering to the edge: where an offset is positive the fillet does not end square against a cap but runs out over the `run_out` of the edge before the stop, its width falling smoothly (a smoothstep of the share along the run-out) from the ball's at `radius` to nothing at the stop, where both its rails meet the edge, which runs on sharp to the vertex. Each section is the conic tangent to both faces at the rails, the ball's arc at full width; across a box's right angle the run-out takes off 13/35 of the full fillet's spandrel over its length. An offset of zero runs the fillet to the vertex as `Solid.fillet()` does. A `run_out` that is not positive, both offsets zero, or offsets and run-outs that leave none of the edge at full width raises `BuildError`.

```python
solid.fillet_asymmetric(edges: Iterable[Edge | int], face: 'int | Query', distance: float, distance_other: float, tolerance: 'float | None' = 1e-06) -> Solid
```
Round the given edges (`Edge` values or their indices) with two set-backs: each edge is cut back `distance` along face `face` (an index; every edge must border it) and `distance_other` along its other face, and the section between is the exact conic tangent to both faces — an elliptic arc, the rolling-ball circle when the distances are equal (then it is `Solid.fillet()` at `d·tan(θ/2)`, Rhino's distance-from-edge rail type). Fusion's asymmetric fillet. Any edge `Solid.fillet()` rounds: the rails are walked across each face by the set-backs (distance along the face, square to the edge) and the conic spans them. Straight edges between planes may also join end to end in a line or meet two at a convex corner with matching sections (a box's top rim, mitred). Corners where the sections differ, or where an edge of another kind meets other picked edges, raises `BuildError`.

```python
solid.fillet_full_round(side: int, centre: int, other_side: int, tolerance: 'float | None' = 1e-06) -> Solid
```
A full round: face `centre` (an index) replaced by a round tangent to faces `side` and `other_side` either side of it — Fusion's full round fillet. A rib's flat top between two parallel walls becomes a half cylinder; a tube's top, a ring between two coaxial walls, becomes a half torus. The radius is not given but solved from the three faces: sides `w` apart give `w/2`. `centre` must be a plane and each side must share an edge with it; a face index past the solid's faces, the same face as both sides, a tapered rib, a disc top, curved end faces and side faces lower than the round raises `BuildError`.

```python
solid.fillet_rule(faces: Iterable[int], radius: float, between: Iterable[int] = (), rule: str = 'all', tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.fillet()` at `radius` of the edges a rule picks — Fusion's rule fillet. With `between` empty every edge with a face in `faces` (indices) is a candidate, otherwise every edge between a face in `faces` and one in `between`; of those `rule` keeps the convex and the concave ones (`all`, the default), the concave ones only (`concave`, the valleys) or the convex ones only (`convex`, the ridges), classed at the solid's own angular tolerance. Smooth edges, and edges convex along part of their length and concave along another, are never picked. No faces, a face index past the solid's faces, an unknown rule, nothing picked, or anything the fillet itself refuses raises `BuildError`.

```python
solid.chamfer(edges: Iterable[Edge | int], distance: float, tolerance: 'float | None' = 1e-06) -> Solid
```
A flat bevel instead of a round: each edge cut back `distance` along both its faces. Any edge `Solid.fillet()` rounds: on curved faces the rails are walked across each face, square to the edge, and the bevel spans them.

```python
solid.chamfer_two_distances(edges: Iterable[Edge | int], face: int, distance: float, distance_other: float, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.chamfer()` with two set-backs: each edge cut back `distance` along face `face` (which every edge must border) and `distance_other` along its other face, the cut flat — a cone round a circular edge. Any edge `Solid.fillet()` rounds, convex or concave, a chain of tangent ones together; on curved faces the rails are walked across each face by the set-backs, square to the edge. Two chamfers meet at a corner in a mitre only with matching distances, three never; a vertex chamfer is `Solid.chamfer_vertex()`. Equal distances are `Solid.chamfer()`. Anything refused raises `BuildError`.

```python
solid.chamfer_angle(edges: Iterable[Edge | int], face: int, distance: float, angle: float, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.chamfer_two_distances()` by a distance and an angle: each edge cut back `distance` along face `face`, the bevel leaving that face at `angle` (radians, in (0, pi), measured inside the material); the other set-back comes from the faces' opening at the edge, so any edge `Solid.fillet()` rounds takes it. A bevel that would never meet the other face raises `BuildError`.

```python
solid.chamfer_varying(edges: Iterable[Edge | int], distance_start: float, distance_end: float, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.chamfer()` with the distance running linearly in arc length along each given edge (`Edge` values or their indices) — SOLIDWORKS's and ACIS's variable chamfer: `distance_start` where the edge's curve starts, `distance_end` where it ends, the same on both faces. Each edge is cut on its own by rails walked across its faces and the flat section between them (one plane along a straight edge between planes) and ends against the faces at its ends. Edges meeting at a corner (a varying chamfer does not mitre one), a closed edge, or a distance not positive raises `BuildError`.

```python
solid.chamfer_law(edges: Iterable[Edge | int], law: 'Sequence[tuple[float, float]]', tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.chamfer()` with the distance following a law along one run of edges between two faces: `law` gives the distance at stations, each `(share, distance)` — the share of the run's arc length from the start of the first edge's curve, 0 to 1 — run through smoothly by a monotone cubic, never swinging past its stations, and held flat before the first and after the last, as `Solid.fillet_law()` runs its radii. One station is `Solid.chamfer()`. Edges between different faces, a closed run, a share outside 0 to 1 or two stations at one share raises `BuildError`.

```python
solid.chamfer_offset(edges: Iterable[Edge | int], offset: float, tolerance: 'float | None' = 1e-06) -> Solid
```
`Solid.chamfer()` measured by offsetting the faces — SOLIDWORKS's offset-face chamfer, FeatureScript's `RAW_OFFSET`: both faces of each given edge offset by `offset` into the material meet on a line, and the bevel runs between that line's feet on the faces, `offset * cot(theta / 2)` back across faces opening at `theta` — `offset` on a box, more on a sharp edge, less on an obtuse one. Straight edges between planes and rims about their axis are `Solid.chamfer()` at that distance, mitred where they meet at one opening; along any other edge the set-back follows the faces' opening station by station. Faces meeting tangent raises `BuildError`.

```python
solid.chamfer_vertex(vertex: int, distances: 'float | Sequence[float]', tolerance: 'float | None' = 1e-06) -> Solid
```
The corner at vertex `vertex` (an index into the vertex list `vertex_count` counts) cut off flat — SOLIDWORKS's vertex chamfer: the plane through the points `distances` along the vertex's three edges from it, one distance for all three or one per edge in the order of the edge list. The cut is exact; a box corner loses the tetrahedron `d1 * d2 * d3 / 6`. A vertex where other than three edges meet, a distance past its edge's end, a concave corner, or a plane that would cut past the corner's own faces raises `BuildError`.

```python
solid.chamfer_faces(face_a: int, face_b: int, distance_a: float, distance_b: float, tolerance: 'float | None' = 1e-06) -> Solid
```
A bevel between faces `face_a` and `face_b` (indices) — SOLIDWORKS's face-face chamfer — `distance_a` back across `face_a` and `distance_b` across `face_b` from where they meet. Faces sharing edges: those edges chamfered as `Solid.chamfer_two_distances()` chamfers them. Two planes apart (a narrower bevel or round between them, a step): the plane through the lines the distances back from where the planes meet cuts away what lies between it and that line, or fills it on a concave pair; exact. Curved faces apart, parallel faces, or a set-back off its face raises `BuildError`.

```python
solid.flip(faces: 'Iterable[int] | None' = None) -> Solid
```
A new solid: faces `faces` (indices) turned the other side out, each with its loops — every face when none is given: a sheet's normal flipped, some faces of it, or a solid turned inside out (which then measures as inverted). A face past the end, or one listed twice, raises `BuildError`.

```python
solid.shell(thickness: float, open: Iterable[int] = (), tolerance: 'float | None' = 1e-06, progress: Progress = None, *, cancel=None) -> Solid
```
Hollow the solid to walls `thickness` thick — inward for a positive thickness, outward (the solid becoming the cavity) for a negative one. The faces listed in `open` are removed so the hollow is reachable.

```python
solid.shell_varied(thickness: float, open: Iterable[int] = (), thicknesses: 'Mapping[int, float] | Iterable[tuple[int, float]]' = (), tolerance: 'float | None' = 1e-06, progress: Progress = None, *, cancel=None) -> Solid
```
Hollow the solid as `shell` does, but with walls of more than one thickness: face `faces[i]` gets a wall `thicknesses[i]` thick, every other face `thickness`. Each goes the same way as `thickness` and names a face that is not open, once. Neighbours of different thicknesses meet where their offsets meet; faces tangent along an edge (a fillet and the walls it rounds) must share one thickness, and a tangent chain given two raises `BuildError`.

`thicknesses` is a `{face: thickness}` map, or (face, thickness) pairs; there is no separate `faces`.

```python
solid.thicken(thickness: float, tolerance: 'float | None' = 1e-06, progress: Progress = None, *, cancel=None) -> Solid
```
A sheet made a solid `thickness` thick: its faces, their twins moved `thickness` along the faces' normals (against them for a negative thickness), and a wall round every open edge. Two faces of a folded sheet meet on their offsets' mitre; a closed sheet thickens to a hollow. Free-form (NURBS) faces offset by a fit held to `tolerance`. A thickness a face cannot take — a radius used up, a free-form offset folding over — raises `BuildError`.

```python
solid.offset(distance: float, tolerance: 'float | None' = None) -> Solid
```
This solid offset by `distance`: every face moved along its outward normal — outward for a positive distance, inward for a negative one — and the moved faces' new neighbours meeting at sharp joins, on their offsets' intersection (no rounded joins). A closed solid grows or shrinks to the solid its moved skin bounds; an open sheet moves to its twin, its rims left open. Each face keeps the colour, id and attributes of the face it was moved from, however far it moved; edges are matched by position. A face the offset uses up is gone, its neighbours meeting sharp. Free-form faces are fitted within `tolerance` (none: the solid's effective tolerance). A distance that is 0, NaN or infinite, a face that folds over, or a skin the offset leaves open raises `BuildError`.

```python
solid.offset_face(face: int, distance: float, tolerance: 'float | None' = None) -> Solid
```
Face `face` alone, as an open sheet moved `distance` along its outward normal (against it for a negative distance), still facing this solid's way, in the face's own colour: `Solid.face_sheet()` then `Solid.offset()`. A face closed on itself — a sphere's only face — gives a closed solid. `tolerance` as for `Solid.offset()`. A face this solid has not, a distance that is 0, NaN or infinite, or an offset that folds over raises `BuildError`.

#### Asking

```python
solid.face_count: int  (property)
```
How many faces.

```python
solid.faces() -> Query
```
Every face, as a `Query` bound to this solid: `s.faces().planar().facing(Z).one()`. Ids are indices into the face list, `0` to `Solid.face_count` less one.

```python
solid.edges() -> Query
```
Every edge, as a `Query` bound to this solid; ids are the rows of `Solid.edge_rows`.

```python
solid.vertices() -> Query
```
Every vertex, as a `Query` bound to this solid; ids are the rows of its vertex table.

```python
solid.face_kind(face: int) -> str
```
A face's surface: `plane`, `cylinder`, `cone`, `sphere`, `torus`, `nurbs`, `revolution`, `extrusion` or `other`.

```python
solid.face_frame(face: int) -> tuple[float, ...]
```
The frame on a face: origin at its centre, z its outward normal, x world X laid onto the face (world Y on a face facing close to X) — `Frame.at()`'s rule, so the top of a box gets the XY plane's axes: place the next primitive or profile on it to build on that face.

```python
solid.bounds: tuple[tuple[float, float, float], tuple[float, float, float]]  (property)
```
The exact axis-aligned box, in double, with no mesh: the extremes of its edges and curved faces themselves — tight, a cylinder of radius 3 boxes to exactly 3 either side (a body whose curved-face trims cannot be drawn falls back to its mesh at a thousandth of its own extent). Worked out once per solid, apart from the tessellation `Solid.mesh()` caches. `Solid.bounds_at()` is the box of the mesh at a tolerance you name.

```python
solid.bounds_at(tolerance: 'float | None') -> tuple[tuple[float, float, float], tuple[float, float, float]]
```
The bounds over the tessellation at `tolerance` — the same cache `Solid.mesh()` fills, so asking both costs one mesh.

```python
solid.is_watertight(tolerance: 'float | None' = 0.05) -> bool
```
Whether `Solid.leaked_edges()` is zero.

```python
solid.edge_beziers(tolerance: 'float | None' = None) -> tuple[float, ...]
```
The edges as rational cubic Béziers, sixteen numbers each — `x, y, z, w` per control point, the point Cartesian and its weight beside it, the record a profile's Béziers use — what a viewer draws the edges by: exact where an edge's curve has a Bézier form (a line one Bézier, a circle quarter-turn conics, a spline its own pieces), flattened within `tolerance` where it has none (left out: the solid's effective tolerance). A tolerance negative or infinite raises `BuildError`.

```python
solid.isocurve_beziers(density: int = 4, tolerance: 'float | None' = None) -> tuple[float, ...]
```
The faces' isoparametric curves as Béziers, sixteen numbers each as `Solid.edge_beziers()` gives them: `density` interior lines each way on every curved face, clipped to the face, plus the lines at the ends of its parameter span; a flat face draws none. Exact where the surface has a closed form for the line (a cylinder's rings are circles), flattened within `tolerance` elsewhere.

```python
solid.face_iso_intervals(face: int, along_u: bool, at: float) -> list[tuple[float, float]]
```
The intervals of the swept parameter along which face `face`'s isocurve lies inside its trims, as Rhino's TrimAwareIsoIntervals, ascending, as `(start, end)` pairs: along `u` at `v = at` when `along_u`, else along `v` at `u = at`. `NurbsCurve.face_isocurves()` gives the pieces as curves. A face past the end or an `at` not finite raises `BuildError`.

```python
solid.mass(accuracy: float = 0.0) -> Mass
```
What this solid measures, per unit density, as a `Mass`: area, volume, centroid, the inertia tensor about the centroid and its principal moments and axes — each figure beside a bound on its own error. Measured on the exact surfaces, refined until every error is under `accuracy` (a share of the figure) or the refinement gives up, which `Mass.accuracy_met` reports; the values are honest either way, they are simply less certain, and the errors say by how much. Volume, centroid and inertia mean something only where the body is closed — `Mass.closed` — and a body whose faces all point inward is measured as if they did not, which `Mass.inverted` says. An accuracy not positive and finite raises `BuildError`.

```python
solid.oriented_box(accuracy: float = 0.0) -> OrientedBox
```
This closed solid's box on its principal axes, as an `OrientedBox`. The axes are the inertia's, so the box is tight along a clear long direction but not the minimal box in general; where two moments are equal (a cube, a cylinder about its axis) any axes in that plane are as principal as the others, so which come back is a free choice. The half-extents are the body's exact extents along the axes, as the exact axis-aligned box finds them along x, y and z, grown by a billionth of the box's diagonal; a body whose curved-face trims cannot be drawn in their parameters is sampled instead, at the tolerance the measurement settled on, and grown by that. It costs about as much as `Solid.mass()` at the same `accuracy`, because the axes come from the same inertia: tens of seconds at 1e-7 on a free-form body read from a file. That integration is kept on the solid, so after `Solid.mass()` at the same `accuracy` the box costs the exact box alone. `accuracy` is relative and moves only the axes; 0 or less asks for the box's own default, 1e-5 — not `measure.default_accuracy`. A coarser `accuracy` (1e-3, say) is the fast route. An open body has no oriented box, and an accuracy that is NaN or infinite raises `BuildError`.

```python
solid.minimal_box(accuracy: float = 0.0) -> OrientedBox
```
The box of least volume found holding this body, in any orientation, as an `OrientedBox` — OCCT's optimal `Bnd_OBB`, Rhino's `Box`, Fusion's minimum oriented box: axes largest extent first, right-handed, the volume `8 hx hy hz`. Searched on the convex hull of a sample meshed at a share `accuracy` of the diagonal (0 or less: 1e-4): every hull face normal with the least rectangle across it (rotating calipers), and the principal axes, the best refined by small rotations. The extents along the axes found are the body's exact ones, grown by a billionth of the diagonal, as the oriented box's are (the sample's, grown by `accuracy`, where a curved face's trims cannot be drawn). A numerical optimum, not a proof: exact when the minimal box has a face flush with a face of the hull (boxes, prisms, cylinders, most machined parts), else a local optimum near the best such box, and never larger than the box on the sample hull's principal axes. Open bodies too. An accuracy that is NaN, infinite or 1 or more raises `BuildError`.

```python
solid.wrapped(offset: float = 0.0, tolerance: 'float | None' = None, planes: 'Iterable[tuple[Point3, Point3]] | None' = None) -> Solid
```
This solid's `wrap`: the convex solid around it, its faces `offset` out, split by `planes` first.

```python
solid.edge_length(edge: 'Edge | int', accuracy: float = 0.0) -> Length
```
The length of one edge over its own range, as a `Length`: `edge` is the index `Solid.edge_rows` uses (Python also takes the `Edge` itself), and `accuracy` the relative accuracy, 0 asking for `measure.default_accuracy`. An edge past the end, or one with no curve to measure, raises `BuildError`. A body whose trims are 2D-only (Rhino `.3dm`, IGES entity 144) has no fillet-table edges at all, so this cannot be asked of it.

```python
solid.edge_point_at_length(edge: 'Edge | int', s: float, accuracy: float = 0.0) -> At
```
The point at arc length `s` along one edge, as an `At`: `s` is absolute, measured from the start of the edge's own range (the `t0` of its `Edge.curve`), and lies in `[0, length]` — past either end by no more than the length's own error is that end, further raises `BuildError`. `edge` is the index `Solid.edge_rows` uses (Python also takes the `Edge` itself); `accuracy` is relative, 0 or less asking for `measure.default_accuracy`. The sample's `segment` is empty on an edge. An edge past the end or with no exact curve, or an accuracy NaN, infinite or 1 or more, raises `BuildError`.

```python
solid.edge_divide_by_count(edge: 'Edge | int', n: int, accuracy: float = 0.0) -> list[At]
```
One edge in `n` pieces of equal arc length, as a list of `At`: an open edge gives `n + 1` samples from its start to its end, a closed one (its range the curve's whole closed loop: a whole circle or ellipse, a closed spline's whole domain) `n`, never its start again. The first sample is exactly the range's start and an open edge's last exactly its end. `n` is 1 to 1,000,000; `accuracy` as `Solid.edge_point_at_length()`, and so are the refusals.

```python
solid.edge_divide_by_length(edge: 'Edge | int', step: float, accuracy: float = 0.0) -> list[At]
```
Samples of one edge every `step` of arc length from its start, as a list of `At`. The last piece is whatever is left over, kept short: an open edge's end is a sample only where a step lands on it (to within the length's error), and a closed edge never repeats its start. A step longer than the edge gives the start alone. `step` is positive and finite and may give at most 999,999 steps; `accuracy` as `Solid.edge_point_at_length()`, and so are the refusals.

```python
Solid.loft_curves(sections: 'Iterable[NurbsCurve]', degree: int = 3, loose: bool = False, closed: bool = False) -> Solid
```
A sheet lofted through `sections` (`NurbsCurve`s): one face on one NURBS surface whose `u` runs along the sections and `v` across them, `degree` across them (lowered to what the sections allow). `loose=True` shapes it by the sections instead — through the first and last only, smoother between; `closed=True` makes it periodic across them, the last section back to the first. Fewer than two sections (three closed) raises `BuildError`.

```python
Solid.sweep_rail(rail: 'NurbsCurve', sections: 'Iterable[NurbsCurve]', frame: str = 'rmf', up: 'Point3 | None' = None, tolerance: 'float | None' = 0.001) -> Solid
```
A sheet of `sections` swept along `rail`: each section carried by the rail's frame from the rail point nearest its centre, the sections between blended by their place along the rail. `frame="rmf"` turns the sections no more than the rail makes them (rotation-minimising); `"fixed"` keeps `up` upright, as a sweep along a car's side does. Fitted through enough stations to lie within `tolerance` of that definition; `Solid.sheet_error` says how close it came.

```python
Solid.rail_revolve(profile: 'NurbsCurve', rail: 'NurbsCurve', axis, scale_height: bool = False, solid: bool = False) -> Solid
```
The surface of `NurbsSurface.rail_revolve()` as a one-face sheet, or with `solid` `True` a closed body: the profile must then be closed, and a rail that is not closed is capped by a plane at each end. Refused as that call is, and (`solid`) for an open profile raises `BuildError`.

```python
Solid.sweep_along(rail: 'NurbsCurve', sections: 'Iterable[NurbsCurve]', guide: 'NurbsCurve | None' = None, *, frame='corrected_frenet', up=None, curvilinear=None, guide_scaling=None, twist=None, scale=None, taper=None, blend='linear', solid=None, tolerance=0.001) -> Solid
```
`sections` swept along `rail` by a trihedron law, as OCCT's pipe shell sweeps: each section carried from the rail point nearest its centre, turned by a twist law and scaled by a scale law, the sections between blended linearly or (`blend="smooth"`) smoothly. `frame`: `"corrected_frenet"` (rotation-minimising), `"frenet"` (a straight stretch of rail raises `BuildError`), `"fixed"`, `"binormal"` (keeping `up`), `"spine"` (the normal toward `guide`, matched by length unless `curvilinear` is false) or `"guide"` (the normal toward where the rail's normal plane crosses `guide`, the sections scaled to it by `guide_scaling` `"scale"` or stretched by `"stretch"`). `twist` is radians by the rail's end or a law — `{"law": "constant" | "linear" | "s" | "interpolated", ...}` over the fraction of the rail's length, its values radians — and `scale` likewise; `taper` leans the rim out by radians instead. A closed solid where the sections close and both ends are plane curves (`solid` unset), else the swept sheet; `solid` true refuses what cannot close. Fitted within `tolerance` (`Solid.sheet_error`).

```python
Solid.pipe_along(rail: 'NurbsCurve', radius: float, thickness: float = 0.0, *, section='circle', caps='flat', frame='corrected_frenet', up=None, twist=None, scale=None, taper=None, tolerance=0.001) -> Solid
```
A pipe along `rail`, as OCCT's pipe and Rhino's thick pipe make one: a circle of `radius` (`section` `"square"` or `"triangle"`, their sides `radius` from the rail), hollow with walls `thickness` thick where above zero. Flat caps make a solid (`caps="none"` leaves a solid pipe's open wall; a hollow one needs its caps); a closed rail makes a ring with no caps. `frame`, `up`, `twist`, `scale` and `taper` as `Solid.sweep_along()`, but no spine or guide. A thickness of the radius or more raises `BuildError`. Fitted within `tolerance` (`Solid.sheet_error`).

```python
Solid.loft_along(sections: 'Iterable[NurbsCurve]', rails: 'Iterable[NurbsCurve]' = (), centreline: 'NurbsCurve | None' = None, *, degree=3, closed=False, start='free', end='free', solid=None, tolerance=0.001) -> Solid
```
`sections` lofted, as OCCT's through-sections and Fusion's loft make one: ruled (`degree` 1) or smooth, `closed` back to the first section. `rails` steer it — each must touch every section within `tolerance`, the loft passing through them — or a `centreline` does, the loft's centre following it. `start` and `end` set the ends: `"free"`, `"normal"` (square to the section), a `direction`, or a `point` the loft runs to (sharp, or `tangent` smooth square to its `axis`); each takes a `weight`. A closed solid where the sections close and each end is a plane curve or a point (`solid` unset), else the lofted sheet. `Solid.sheet_error` is the steered fit's error (0 unsteered). A rail missing a section, by how far, raises `BuildError`.

```python
Solid.varsweep(path: 'NurbsCurve', section: 'str | Sketch', guides: 'Iterable[NurbsCurve]' = (), *, guide_points=None, frame='corrected_frenet', up=None, x_axis=None, stations=None, solid=None, tolerance=0.001) -> Solid
```
A variational sweep: the section sketch — a `Sketch` or its JSON — drawn in the plane square to `path` (its origin on the path, its x axis along the frame's first normal, or along `x_axis` at the path's start) and solved again at every station along it. Its dimensions' `"=expressions"` read `s`, the fraction of the path's length travelled, and `distance`, the length travelled, so a dimension can follow any law along the path; guide `i` pins the sketch point `guide_points[i]` where it crosses the station's plane, and the rest of the section is solved around it. `frame`: `"corrected_frenet"`, `"frenet"`, `"fixed"` or `"binormal"` (keeping `up`). Each station is solved from its neighbour's solution, and the skin takes stations until every midway section lies within `tolerance` (`Solid.sheet_error`); `stations` sets the fewest. One closed loop, with any holes inside it, makes a closed solid; one open chain a sheet. A station whose solve fails, whose loops change, whose section jumps to another solution, or that a guide misses raises `BuildError`, naming its `s`.

```python
Solid.sweep_two_rails(rail_a: 'NurbsCurve', rail_b: 'NurbsCurve', sections: 'Iterable[NurbsCurve]', tolerance: 'float | None' = 0.001) -> Solid
```
A sheet of `sections` swept between two rails: each section's first end on `rail_a` and its last on `rail_b`, carried by the rotation and uniform scale that keep them there, the rails matched by arc length (so a section spreads as the rails do). A section whose ends are not on the rails raises `BuildError`. Fitted within `tolerance` (`Solid.sheet_error`).

```python
Solid.edge_surface(curves: 'Iterable[NurbsCurve]', tolerance: 'float | None' = 0.001) -> Solid
```
The Coons sheet of 2, 3 or 4 boundary curves meeting end to end within `tolerance`, given in order round the boundary (each either way round): three leave the fourth side a point, two give the ruled sheet between them. Exact for non-rational boundaries; rational ones (arcs) are fitted first, and `Solid.sheet_error` is that fit's error. Curves that do not meet raises `BuildError`.

```python
Solid.network_surface(u_curves: 'Iterable[NurbsCurve]', v_curves: 'Iterable[NurbsCurve]', tolerance: 'float | None' = 0.001) -> Solid
```
The Gordon sheet of a curve network: `u_curves` in order across one way, `v_curves` across the other, every one of the first crossing every one of the second within `tolerance`. The curves are re-fitted so their crossings share parameters, then blended; `Solid.sheet_error` is the largest distance from the sheet to the curves given. A pair that does not cross raises `BuildError`, naming both.

```python
solid.continuity(side: str, other: 'Solid', other_side: str, face: int = 0, other_face: int = 0, samples: int = 64) -> Continuity
```
How well this solid's face `face` meets `other`'s face `other_face` along their sides — a side is `"u0"`, `"u1"`, `"v0"` or `"v1"`, a boundary isocurve of the face's NURBS surface — as a `Continuity`: the largest gap between the sides (G0), the largest angle between their normals (G1), the largest difference of curvature across the edge (G2), each with where it is, from `samples` points along the first side. A face that is not NURBS, or a side that is not one of the four, raises `BuildError`.

```python
solid.edge_continuity(edge: 'Edge | int', samples: int = 64) -> Continuity
```
How well the two faces of edge `edge` (an `Edge` or its index) meet along it, as a `Continuity`: `samples` points along the edge, each projected onto both faces, and the largest gap between the two (G0), angle between the faces' normals (G1; each normal the way its face faces, so a square crease reads pi/2) and difference of their normal curvatures across the edge (G2), each with where it is. Any two faces of one body, of any kind of surface — where `Solid.continuity()` compares two NURBS faces' sides. A test fails a design on these: a G1 seam reads an angle near 0, a G2 one a curvature near 0 too. An edge bounding one face, or three, raises `BuildError`.

```python
solid.faired(tolerance: 'float | None' = 0.001, degree: int = 3, controls: 'tuple[int, int] | None' = None, keep: 'int | None | dict[str, int | None] | tuple[int | None, int | None, int | None, int | None]' = 2, no_inflection: 'str | None' = None, face: int = 0) -> Solid
```
Face `face` faired, as a sheet of its own: the smoothest surface within `tolerance` of its NURBS surface — least squares plus its third derivatives squared, what a zebra's ripple costs, weighed as heavily as the tolerance allows — so a sheet lofted through traced sections comes back calm between them. `controls` none fairs on the face's own net, its degree raised to `degree` (3 to 7) and its spans split to a dozen each way at least, keeping a kept side exactly; `(n_u, n_v)` fairs on a uniform net that size, its kept sides within the tolerance. `keep` says what each side keeps, one level for all four or one per side (`"u0"`, `"u1"`, `"v0"`, `"v1"`): none free to move, 0 its position, 1 the tangent plane across it, 2 its curvature too — what `Solid.match()` gave it. `no_inflection` `"u"`, `"v"` or `"uv"` holds the isocurves along those directions from turning their curvature over. `Solid.sheet_error` is the largest distance between the two surfaces. A rational face, a degree outside 3 to 7, or a tolerance no such fair is within raises `BuildError`, the last with the nearest distance found.

```python
solid.curvature_turns(face: int = 0, samples: int = 32) -> CurvatureTurns
```
Where face `face`'s Gaussian and mean curvature change sign, on a grid of `samples` steps each way over its surface (8 at fewest), as a `CurvatureTurns`: how many separate areas of each sign, and the points between opposite signs. A dome or a saddle reads one area and no turn; a sheet whose sections wobble reads several — the surface's `NurbsCurve.inflections()`. A face index out of range raises `BuildError`.

```python
solid.highlight_kink(edge: 'Edge | int', samples: int = 64) -> HighlightKink
```
The worst kink of the highlight lines crossing edge `edge` (an `Edge` or its index), at `samples` points along it, as a `HighlightKink`: the lines of straight light tubes a body's size away from the surface, every tube direction tried. They run on through an edge where the two faces' curvatures agree (G2) and kink where it jumps — a fillet's seam beside a flat face. Beside `Solid.edge_continuity()`'s curvature jump, this is the number a zebra shows. An edge bounding one face, or three, raises `BuildError`.

```python
solid.face_point(face: int, p: Point3, tolerance: 'float | None' = None) -> FacePoint
```
Where point `p` lies against face `face`, as a `FacePoint`: its nearest point of the face (exact, inside the trims or on their boundary) and `where` — inside, on the boundary (on an edge or a vertex of the face, or within `tolerance` of one) or off (farther than `tolerance`). Fusion's `isPointOnFace` is "not off"; Rhino's `IsPointOnFace` the same three. `tolerance` none (or 0) is the solid's `effective_tolerance`. A face out of range, a point not finite or a tolerance negative or infinite raises `BuildError`.

```python
solid.face_inner_point(face: int) -> FacePoint
```
A point strictly inside face `face`'s trims, on its surface, as a `FacePoint` (inside, distance 0) — Fusion's `pointOnFace`. A face out of range, or one where no point inside is found, raises `BuildError`.

```python
solid.edge_point(edge: 'Edge | int', p: Point3, tolerance: 'float | None' = None) -> EdgePoint
```
The nearest point to `p` of edge `edge` (an `Edge` or its index) on its own curve over its range, as an `EdgePoint`: the point, the curve's parameter `t` there (as `Solid.edge_closest_point()`'s) and `on` where it is within `tolerance` (none: the solid's `effective_tolerance`). An edge out of range, a point not finite or a tolerance negative or infinite raises `BuildError`.

```python
solid.edge_inner_point(edge: 'Edge | int') -> EdgePoint
```
A point on edge `edge`: its curve at the middle of its range (a whole circle half a turn from its start), as an `EdgePoint` — Fusion's `pointOnEdge`. An edge out of range raises `BuildError`.

```python
solid.face_area(face: int, accuracy: float = 0.0) -> FaceArea
```
Face `face`'s exact area to the relative `accuracy` (0 asks for the default), as a `FaceArea` — Onshape's `evArea`, SOLIDWORKS's `IFace2.GetArea`, Fusion's `BRepFace.area`: the face taken out alone and measured as `Solid.mass()` measures a body, so the faces' areas add up to the body's within their errors. Not `Solid.face_size()` (the face's flattened width and height), and not the display mesh's area. A face out of range, or an accuracy not finite, raises `BuildError`.

```python
solid.faces_mass(faces: Iterable[int], accuracy: float = 0.0) -> AreaMass
```
The faces `faces` as one thin shell of unit areal density, to the relative `accuracy` (0 asks for the default), as an `AreaMass` — NX's `CreateMeasureFaceBuilder`, SOLIDWORKS's mass properties of selected faces, OpenCascade's `BRepGProp::SurfaceProperties` over a face set: area, centroid, inertia about the centroid, principal moments, axes and radii of gyration, each beside a bound on its error. The faces are taken out as one sheet and measured as `Solid.mass()` measures a body, so their senses do not matter and they need not close. No faces, a face out of range or named twice, or an accuracy not finite, raises `BuildError`.

```python
solid.edges_mass(edges: 'Iterable[Edge | int]', accuracy: float = 0.0) -> LengthMass
```
The edges `edges` as one wire of unit length density, each over its own range, to the relative `accuracy` (0 asks for the default), as a `LengthMass` — the figures `NurbsCurve.mass()` gives a curve, for a set of edges. No edges, an edge out of range, named twice or with no exact curve, or an accuracy not finite, raises `BuildError`.

```python
solid.face_size(face: int) -> tuple[float, float]
```
The width and height of the rectangle face `face` would flatten to — Rhino's `GetSurfaceSize`: over the uv box its trims span, the longest of five `u`-isocurves and the longest of five `v`-isocurves. A face out of range raises `BuildError`.

```python
solid.edge_convexity(edge: 'Edge | int', angular_tolerance: 'float | None' = None, samples: int = 16) -> EdgeConvexity
```
How edge `edge`'s two faces meet along it, at `samples` points (16 at fewest), as an `EdgeConvexity`: smooth (within `angular_tolerance` of tangent everywhere), convex (a ridge), concave (a valley), mixed (both along it) or open (one face, or three and more), with the smallest and largest signed turn between the faces' normals. `angular_tolerance` none (or 0) is the angle the solid declares, else the option `tolerance.angular` (see `set_option`). An edge out of range, or an angular tolerance negative, infinite or not below a right angle, raises `BuildError`.

```python
solid.edges_convexity(angular_tolerance: 'float | None' = None) -> list[str]
```
Every edge's convexity kind (as `Solid.edge_convexity()`'s, at 16 samples), in the order of `Solid.edge_rows`.

```python
solid.edge_convexity_at(edge: 'Edge | int', t: float, angular_tolerance: 'float | None' = None) -> tuple[str, float]
```
How edge `edge`'s faces meet at parameter `t` of its curve's range (`t0` to `t1` of the edge's `Edge.curve`): the kind — `"smooth"` (within `angular_tolerance` of tangent), `"convex"`, `"concave"` or `"open"` (not between two faces), as `Solid.edge_convexity()` words them — and the signed turn between the faces' normals there, in radians, positive convex. `angular_tolerance` left out (or 0) is the angle the solid declares. An edge out of range, a `t` outside the range, a bad angular tolerance or an edge whose faces' sides cannot be told raises `BuildError`.

```python
solid.edge_is_smooth_manifold(edge: 'Edge | int', angular_tolerance: 'float | None' = None) -> bool
```
Whether edge `edge` is a smooth manifold edge: between exactly two faces (or a face's own seam) and smooth all along at `angular_tolerance` (left out, or 0, the angle the solid declares). An edge out of range or a bad angular tolerance raises `BuildError`.

```python
solid.tangent_faces(face: int, angular_tolerance: 'float | None' = None) -> list[int]
```
Face `face` and every face reached from it across edges whose faces meet smoothly (`Solid.edge_convexity()` smooth at `angular_tolerance`): breadth first, the face first, then each face's new neighbours ascending — Fusion's `tangentiallyConnectedFaces`. A face out of range raises `BuildError`.

```python
solid.tangent_edges(edge: 'Edge | int', angular_tolerance: 'float | None' = None) -> list[int]
```
Edge `edge` and every edge reached from it through vertices where two edges' curves run on with the same tangent, in the order found (the edge first) — Fusion's `tangentiallyConnectedEdges`. An edge out of range raises `BuildError`.

```python
solid.tangent_face_groups(angular_tolerance: 'float | None' = None) -> list[list[int]]
```
The faces in groups joined smoothly (as `Solid.tangent_faces()`), each group's faces ascending, the groups in the order of their lowest face — Rhino's `GetTangentConnectedComponents`, as face groups.

```python
solid.angle_to(kind: str, index: 'Edge | int', other: 'Solid', other_kind: str, other_index: 'Edge | int') -> Angle
```
The angle between this solid's face or edge `index` and `other`'s (`other` may be this solid), as an `Angle`: a planar face is read as its plane, a cylinder's, cone's or revolved face as its axis, a straight edge as its line, a circular edge as its circle's plane — Fusion's `measureAngle`. Two planes read the angle between their outward normals (0 to pi), two lines between their directions (0 to pi), a line and a plane the line's angle to the plane (0 to pi/2). Any other face or edge, or an index out of range, raises `BuildError`.

```python
solid.face_minimum_radius(face: int, samples: int = 16) -> MinimumRadius
```
Face `face`'s smallest radius of curvature, `1 / max(|k1|, |k2|)`, as a `MinimumRadius`: a plane infinite, a cylinder or a sphere its radius, a cone and a torus in closed form over the face's trims, any other face on a grid of `samples` steps each way (16 at fewest) polished at its tightest — Fusion's `MinimumRadiusAnalyses`. A face out of range raises `BuildError`.

```python
solid.face_curvature_at(face: int, point: Point3) -> FaceCurvature
```
Face `face`'s curvature at its nearest point to `point`, as a `FaceCurvature`: exact, from the face's own surface — a plane, a quadric or a NURBS read in closed form or from its basis, a swept surface's derivatives differenced — never from a mesh; a parametric pole (a sphere's) read just beside it. The curvatures are signed positive where the face bends away from its outward normal. A face out of range, or a point where the face has no normal (an apex), raises `BuildError`.

```python
solid.face_curvature_map(face: int, samples: int = 32) -> FaceCurvatureMap
```
Face `face`'s curvature over all of it, as a `FaceCurvatureMap` — Fusion's curvature map, NX's face curvature analysis, as numbers: a `samples` x `samples` grid over the uv box the face's trims span, each sample inside the trims read exactly as `Solid.face_curvature_at()` reads it. A face out of range, or one where no sample has a normal, raises `BuildError`.

```python
solid.face_slope(face: int, direction: Point3, samples: int = 32) -> FaceSlope
```
Face `face`'s slope against `direction`, as a `FaceSlope`: the angle between its outward normal and the direction (0 facing along it, pi/2 standing square to it) over a `samples` x `samples` grid — NX's slope analysis. A direction with no length raises `BuildError`.

```python
solid.points_deviation(face: int, points: 'Iterable[Point3]', tolerance: 'float | None' = None) -> FaceDeviation
```
How far `points` stand off face `face`, as a `FaceDeviation` — NX's deviation gauge: each point measured to its nearest point of the trimmed face, signed by the face's outward normal (positive outside), and counted within `tolerance` (`None` or 0: the solid's effective tolerance). No points, or a point not finite, raises `BuildError`.

```python
solid.faces_deviation(face: int, other: 'Solid', other_face: int, samples: int = 32, tolerance: 'float | None' = None) -> FaceDeviation
```
How far face `face` stands off `other`'s face `other_face`, as a `FaceDeviation`: a `samples` x `samples` grid of the first face measured to the second as `Solid.points_deviation()` measures, and the largest angle between their outward normals there.

```python
solid.face_tangent_plane_at_edge(face: int, edge: 'Edge | int', t: float = 0.5) -> EdgeTangentPlane
```
Face `face`'s tangent plane at `t` (0 to 1) along its edge `edge`, as an `EdgeTangentPlane` — Onshape's `evFaceTangentPlaneAtEdge`: the edge's point, the face's outward normal, the edge's tangent and the direction into the face. An edge that does not bound the face raises `BuildError`.

```python
solid.match(side: str, other: 'Solid', other_side: str, level: int = 2, face: int = 0, other_face: int = 0) -> Solid
```
Face `face` as a sheet of its own, its side `side` bent to meet `other`'s `other_side` at G`level`: 0 onto the other side, 1 into its tangent plane, 2 with its curvature too. The opposite side stays where it was; the face is refined across the edge first if it has too few rows. Both faces non-rational NURBS: a rational one, or a level outside 0 to 2, raises `BuildError`.

```python
Solid.fillet_surfaces(a: 'Solid', b: 'Solid', radius: float, radius_end: 'float | None' = None, flip_a: bool = False, flip_b: bool = False, tolerance: 'float | None' = 0.001, face_a: int = 0, face_b: int = 0) -> tuple[Solid, NurbsCurve, NurbsCurve]
```
The rolling-ball fillet between `a`'s face `face_a` and `b`'s face `face_b` — their whole NURBS surfaces — as `(fillet, rail_a, rail_b)`: the fillet sheet (its `Solid.sheet_error` set) and the `NurbsCurve`s the ball touches each face along, to trim the faces back with `Solid.trim_by_curve()` and join the three with `Solid.join_sheets()`. The ball sits on the side each face's normal points to (`flip_a`, `flip_b` turn it to the other side); its radius is `radius`, or runs linearly from `radius` at the fillet's first end to `radius_end` at its last. A radius not positive, or sides where the ball cannot touch both faces, raises `BuildError`.

```python
Solid.face_blend(a: 'Solid', faces_a: Iterable[int], b: 'Solid', faces_b: Iterable[int], radius: 'float | Iterable[tuple[float, float]]', flip_a: bool = False, flip_b: bool = False, cliff_edge: 'int | None' = None, help: 'Point3 | None' = None, tolerance: 'float | None' = 0.001) -> tuple[Solid, NurbsCurve, NurbsCurve]
```
The rolling-ball blend between face sets, as NX's face blend, as `(blend, rail_a, rail_b)`: the ball tangent to `a`'s faces `faces_a` and `b`'s faces `faces_b` (NURBS faces; `a` and `b` may be the same body), rolling across the boundaries between each set's faces, on the side each face's normal points to (`flip_a`, `flip_b` turn it to the other side). The radius is `radius`, or a law: `(share, radius)` stations along the blend, shares rising from 0 to 1, run through the monotone cubic `Solid.fillet_law()` uses. `cliff_edge`, an edge of `a`, holds that side to the edge instead of faces: the blend passes through it. `help` picks which of several places the ball can sit: the one nearest the point. The blend sheet has its `Solid.sheet_error` set; the rails are the `NurbsCurve`s the ball touches each side along, to trim the faces back with `Solid.trim_by_curve()` and join with `Solid.join_sheets()`. A face that is not a NURBS face, stations out of order or not positive, or no place both sides hold the ball raises `BuildError`.

```python
Solid.hold_line_blend(a: 'Solid', faces_a: Iterable[int], hold: 'NurbsCurve', b: 'Solid', faces_b: Iterable[int], flip_a: bool = False, flip_b: bool = False, tolerance: 'float | None' = 0.001) -> tuple[Solid, NurbsCurve, NurbsCurve]
```
The hold-line blend, as ACIS's holdline blend: the rolling ball touching `a`'s faces `faces_a` exactly along `hold` (a curve on them) and tangent to `b`'s faces `faces_b`, its radius whatever puts it there — the blend's width set by the hold line, not a radius. Sides and returns as `Solid.face_blend()`; the first rail is the hold line.

```python
Solid.styled_blend(a: 'Solid', faces_a: Iterable[int], hold_a: 'NurbsCurve', b: 'Solid', faces_b: Iterable[int], hold_b: 'NurbsCurve', level: int = 2, bulge: float = 1.0, tolerance: 'float | None' = 0.001) -> Solid
```
The styled blend between two tangent hold-lines, as NX's styled blend: a sheet from `hold_a` on `a`'s faces `faces_a` to `hold_b` on `b`'s faces `faces_b`, each section leaving its face square to the hold line, tangent to it at `level` 1 (a cubic across) or with the face's normal curvature matched too at `level` 2 (a quintic). `bulge` (positive, 1 usual) scales how far the sections run along the faces. The sheet's `u` runs across from `a` to `b`, `v` along the hold lines; its `Solid.sheet_error` is set. A level not 1 or 2, a bulge not positive, a face not a NURBS face or hold lines that touch raises `BuildError`.

```python
Solid.blend_sides(a: 'Solid', side_a: str, b: 'Solid', side_b: str, level: int = 2, bulge: float = 1.0, face_a: int = 0, face_b: int = 0) -> Solid
```
A sheet spanning from `a`'s side `side_a` to `b`'s side `side_b`, meeting each at G`level` (1 a cubic across, 2 a quintic, matching curvature too); `bulge` scales how far it leaves each edge along its neighbour's tangent. Both faces non-rational NURBS.

```python
Solid.n_sided_patch(boundaries: 'Iterable[Any]', bulge: float = 1.0, tolerance: 'float | None' = 0.01) -> Solid
```
The sheet filling a hole of three or more sides — where several character lines meet, which four-sided patches cannot close: N four-sided NURBS faces round a central point, one per corner, meeting each other at G1 or G2. Each of `boundaries`, in order round the hole and either way round, is a sheet's side met at G2, `(sheet, side)`; `(sheet, side, level)` with `level` 0, 1 or 2; a dict with `sheet`, `side` and any of `level`, `face` and `range` (`(from, to)` of the side's parameter: `(0, 1)` the whole side, `(1, 0)` the whole side backwards); or a `NurbsCurve`, met at G0. A side is `"u0"`, `"u1"`, `"v0"` or `"v1"`. The boundaries must meet end to end within `tolerance`; `bulge` scales how far the patch leaves each neighbour along its own tangent. Face `i` meets boundary `i`'s second half along its `"v0"` side and boundary `i + 1`'s first half along its `"u1"`, so `Solid.continuity()` measures each neighbour; `Solid.patch_report` holds the worst of them. It joins its neighbours with `Solid.join_sheets()`. Fewer than three boundaries, ends that do not meet, two boundaries running on tangent through a corner, or a rational boundary raises `BuildError`.

```python
Solid.n_sided_patch_guided(boundaries: 'Iterable[Any]', guides: 'Iterable[NurbsCurve]' = (), points: 'Iterable[Point3]' = (), bulge: float = 1.0, tolerance: 'float | None' = 0.01) -> Solid
```
`Solid.n_sided_patch()` passing through interior `guides` (`NurbsCurve`s) and `points` too — Fusion's patch with interior rails and points, Onshape's fill with guides: the patch is solved, each guide sample's foot found on it, and solved again through the feet, each boundary still met at its level. The `PatchReport`'s `guides` is the largest distance from the guides to the patch. A guide curve that is not valid or a point not finite raises `BuildError`.

```python
Solid.loft_matched(sections: 'Iterable[NurbsCurve]', start: 'Any' = None, end: 'Any' = None, degree: int = 3) -> Solid
```
The sheet lofted through `sections` (as `Solid.loft_curves()`, `degree` across them) with its first section meeting `start`'s face and its last `end`'s at G0, G1 or G2 — Onshape's loft with `MATCH_TANGENT` / `MATCH_CURVATURE`, NX's through curves with continuity to faces. Each end is free, or a face of a body and a level (and a weight: how fast the loft leaves the face, 1 as it would unmatched); the end sections lie on their faces, the faces may be any kind of surface, and the loft still passes every section. `Solid.match_report` gives each end's `Continuity` against its face. A face out of range, a level above 2 or a rational section at a matched end raises `BuildError`.

```python
Solid.network_surface_matched(u_curves: 'Iterable[NurbsCurve]', v_curves: 'Iterable[NurbsCurve]', sides: 'Iterable[Any]' = (), tolerance: 'float | None' = 0.001) -> Solid
```
`Solid.network_surface()` with its four boundary curves meeting faces at G0, G1 or G2 — NX's through curve mesh: `sides` in the order the first `u` curve, the last `u` curve, the first `v` curve, the last `v` curve, each free or a face match as `Solid.loft_matched()` takes one. Each matched side is bent the least that meets its face, the curves across kept; `Solid.sheet_error` is the largest distance from the sheet to every curve and `Solid.match_report` each side's `Continuity` against its face.

```python
solid.patch_report  (attribute)
```
On a sheet from `Solid.n_sided_patch()`, the `PatchReport` of how well it meets; `None` on every other solid.

```python
solid.match_report  (attribute)
```
On a sheet from `Solid.loft_matched()` (two: start, end) or `Solid.network_surface_matched()` (four sides), each matched end's `Continuity` against its face — the gap, the angle between the tangent planes and the normal-curvature jump; all zero where free. `None` on every other solid.

```python
solid.sheet_error  (attribute)
```
On a sheet from `Solid.sweep_rail()`, `Solid.sweep_two_rails()`, `Solid.edge_surface()` or `Solid.network_surface()`, how far it came from its definition; `None` on every other solid.

```python
solid.contains(point: Point3, tolerance: 'float | None' = 0.05) -> str
```
Where `point` is relative to this closed solid: inside, outside, or on, within `tolerance` of its boundary — absolute, in model units (0.05 by default). The body is meshed on every call; for more than a few points build a `Solid.classifier()` once. An open body, a point not finite, or a tolerance not positive and finite raises `BuildError`.

```python
solid.point_inside(tolerance: 'float | None' = None) -> tuple[float, float, float]
```
A point strictly inside this closed solid (Rhino's `Brep.GetPointInside`): a ray shot inward from a point inside one of its faces, the midpoint to its next hit, kept where the solid classifies it inside at `tolerance` (`None`: the effective tolerance). A body where no face gives one (an open body) raises `BuildError`.

```python
solid.classifier(tolerance: 'float | None' = 0.05) -> Classifier
```
A `Classifier` for this closed solid at `tolerance` — absolute, in model units (0.05 by default): the body meshed once, then asked point after point. It keeps its own reference to the body, so it goes on answering after this solid is closed. An open body, or a tolerance not positive and finite, raises `BuildError`.

```python
solid.closest(other: 'Solid', tolerance: 'float | None' = 0.05, progress: Progress = None, *, cancel=None) -> Closest
```
The closest points between this solid's boundary and `other`'s, to `tolerance` — absolute, in model units (0.05 by default) — as a `Closest`; this solid is side `a`. Boundaries are measured, not volumes: a solid wholly inside another is the gap between their skins, not 0, and boundaries that cross are 0 apart (ask `Solid.contains()` for containment). `progress`, where the wrapper takes one, hears "meshing", "pruning" and "refining"; in the browser it is never called. A tolerance not positive and finite, or a solid with no faces, raises `BuildError`. Whether two parts overlap, touch or lie within a clearance of each other is `clash`'s question, asked of a whole set.

```python
solid.closest_point(p: Point3, max_distance: 'float | None' = None, tolerance: 'float | None' = None) -> PointFoot | None
```
The nearest point of this solid's boundary to `p`, as a `PointFoot`, or `None` where it lies beyond `max_distance` (Rhino's `maximumDistance`). A point inside a closed body is answered by its nearest boundary point, not 0. `max_distance` none, NaN or infinite is no limit; a point a rounding error past it is not beyond, so 0 finds a point that lies on the body. `tolerance` — absolute, in model units — is unset when none, 0 or NaN, and the tolerance policy then resolves it to the solid's effective tolerance; it sizes the mesh search only: every face within reach is refined exactly, and where a nearer candidate fails to refine the mesh's answer comes back with `refined` false, within `[d - 2/3 tolerance, d + tolerance]` of the true distance `d`. The body is meshed on every call; for more than a few points build a `Solid.projector()` once. A point not finite, a negative `max_distance`, a negative or infinite tolerance, or a body that meshes to nothing raises `BuildError`.

```python
solid.projector(tolerance: 'float | None' = None) -> Projector
```
A `Projector` for this solid at `tolerance` (none, 0 or NaN is unset, which the tolerance policy resolves to the solid's effective tolerance): the body meshed once, then asked `Projector.closest_point()` point after point, the same answers as `Solid.closest_point()` — a `refined` false answer within `[d - 2/3 tolerance, d + tolerance]` of the true distance `d`. It keeps its own reference to the body, so it goes on answering after this solid is closed. Open bodies and sheets are accepted. A negative or infinite tolerance, or a body that meshes to nothing, raises `BuildError`.

```python
solid.curve_closest_points(curve: 'NurbsCurve', max_distance: 'float | None' = None, tolerance: 'float | None' = None) -> CurveBodyFoot | None
```
The nearest points of `curve` and this solid's boundary, as a `CurveBodyFoot`, or `None` where the body lies beyond `max_distance` (none, NaN or infinite: no limit). Where the curve passes through the boundary the answer is a `crossing`, `distance` exactly 0, at the earliest crossing in `t`. `tolerance` — absolute, in model units; none, 0 or NaN is unset, which the tolerance policy resolves to the solid's effective tolerance — sizes the march along the curve and the mesh search: a `refined` false answer is within `[d - 2/3 tolerance, d + tolerance]` of the true distance `d`. The body is meshed on every call; for more than a few curves build a `Solid.projector()` once and ask `Projector.curve_closest_points()`. A negative `max_distance`, a negative or infinite tolerance, a body that meshes to nothing, or a curve too long for the tolerance raises `BuildError`.

```python
solid.curve_hits(curve: 'NurbsCurve', tolerance: 'float | None' = None, face: 'int | None' = None) -> list[FaceHit]
```
Where `curve` meets this solid's faces within `tolerance` (Rhino's `Intersection.CurveBrep`; with `face` only that face, `CurveBrepFace`; OCCT's `IntCurvesFace_ShapeIntersector`), in order along the curve, one `FaceHit` each: crossings, touches and overlaps (the curve along a face; its overlap curve is the curve trimmed to `t0 .. t1`). Each face is the exact distance to the trimmed face, no mesh: a stretch of the curve is dropped only where its Bezier hull proves it farther than `tolerance`. A crossing through an edge two faces share is one hit, on the lower face. `tolerance` `None` is the solid's effective tolerance. A face past the solid's or an invalid curve raises `BuildError`.

```python
solid.ray_hits(origin: Point3, direction: Point3, tolerance: 'float | None' = None) -> list[FaceHit]
```
Where the ray from `origin` along `direction` meets this solid's faces, in order along it (FeatureScript's `evRaycast`, Fusion's `findBRepUsingRay`), one `FaceHit` each with `t` the ray's parameter in units of `direction`'s length — `Solid.curve_hits()` on the ray. A direction with no length raises `BuildError`.

```python
solid.triangle_mesh(tolerance: 'float | None' = None) -> TriangleMesh
```
This solid's **measuring** tessellation as a `TriangleMesh`: the mesh the measuring queries search, within a third of `tolerance` of the surface — finer than the display mesh `Solid.mesh()` gives at the same tolerance. Answers against it are exact for the mesh, not for the body. `tolerance` — absolute, in model units; none, 0 or NaN is unset, which the tolerance policy resolves to the solid's effective tolerance. The mesh is a copy: it answers on after this solid is closed. A negative or infinite tolerance, or a body that meshes to nothing, raises `BuildError`.

```python
solid.face_surface(face: int) -> NurbsSurface
```
Face `face`'s surface (its row in the face table), its trims ignored, as an exact `NurbsSurface`: a NURBS face as it is (clamped if it came unclamped); a cylinder, cone, sphere or torus in its exact rational form over a parameter range that covers the face (never smaller, but for a rare holed tube face); a plane as the bilinear patch over the rectangle its trims span. `(u, v)` are the NURBS's own parameters. The surface is a copy: it answers on after this solid is closed. A face out of range or a surface with no exact NURBS form raises `BuildError`.

```python
solid.face_poles(face: int, degree_u: int = 0, degree_v: int = 0, spans_u: int = 0, spans_v: int = 0) -> NurbsSurface
```
The net `Solid.move_face_poles()` moves on face `face` with the same grid, as a `NurbsSurface`: the face's exact NURBS (a plane, cylinder, cone, sphere, torus or swept face converted exactly, a NURBS face as it is) over its own trims' parameter box with no margin — a box face's patch runs from edge to edge — its degree raised to at least `degree_u`, `degree_v` and its knot spans split to at least `spans_u`, `spans_v` (0 leaves one as it is). The surface is the face's own; only the net is finer. Pole `(i, j)` is control point `i * count_v + j`. A face out of range, a surface with no exact NURBS form, a degree above 9 or more than 256 spans raises `BuildError`.

```python
solid.face_closest_point(face: int, p: Point3) -> PointFoot
```
The nearest point to `p` of face `face` alone, inside its trims or on its boundary, as a `PointFoot`: exact, with no mesh, so always `refined`. A foot on the face's boundary names the edge or vertex it lies on. A face past the end (`face_closest_point: face 99 of 6`), a point not finite, or a face that gives no point raises `BuildError`.

```python
solid.edge_closest_point(edge: 'Edge | int', p: Point3) -> tuple[float, tuple[float, float, float], float]
```
The nearest point to `p` of one edge, on its own curve over its range: `(t, point, distance)`, `t` the curve's parameter as `Edge.curve` and `Solid.edge_point_at_length()` use it. `edge` is the index `Solid.edge_rows` uses — a `PointFoot`'s `edge` (Python also takes the `Edge` itself). Exact, with no mesh. An edge past the end, one with no exact curve, or a point not finite raises `BuildError`.

```python
solid.face_geometry(face: int) -> Surface
```
Face `face`'s surface as data, a `Surface` (Fusion's `BRepFace.geometry`, Revit's `CylindricalSurface`, `ConicalSurface`, `RevolvedSurface`): its kind and the numbers that define it exactly — a plane's frame, a cylinder's axis and radius, a cone's half-angle, a sphere's centre, a torus's radii, a revolution's or an extrusion's profile — and whether the face is reversed against it. A NURBS face carries its `NurbsSurface` (`Solid.face_surface()`'s). A face out of range or with no surface raises `BuildError`.

```python
solid.entity_distance(kind_a: 'str | int', index_a: int, other: 'Solid', kind_b: 'str | int', index_b: int, tolerance: 'float | None' = None) -> EntityDistance
```
The least distance between one chosen entity of this solid and one of `other` — this solid again for two of its own (Fusion's `measureMinimumDistance`, FeatureScript's `evDistance`, SOLIDWORKS' `IMeasure.Distance`, ACIS's `api_entity_entity_distance`) — as an `EntityDistance`. Each side is a kind, `"body"`, `"face"`, `"edge"` or `"vertex"`, and its index (a face's row, an edge's as `Solid.edge_rows` numbers them, a vertex's; ignored for a body). Exact for a vertex against a face or an edge and for two edges; for a face or a body the search is seeded on the meshes at `tolerance` (`None`: the effective tolerance) and refined on the faces, `error` bounding how far the distance may lie above the true one. An index out of range, an unknown kind or a tolerance not finite raises `BuildError`.

```python
solid.frame_at_angle(edge: 'Edge | int', angle: float, face: 'int | None' = None) -> Frame
```
The plane through straight edge `edge` at `angle` (radians) to the plane of flat face `face` (`None`: the first flat face on the edge), turned about the edge by the right-hand rule; 0 is the face's own plane (Fusion's `AtAngleDefinition`, SOLIDWORKS' angle reference plane). Origin the edge's start, x along it. A curved edge, a face that is not flat or an edge off its plane raises `BuildError`.

```python
solid.frame_tangent(face: int, point: Point3) -> Frame
```
The plane tangent to face `face` where it comes nearest `point`: origin there, z the face's outward normal (Fusion's `TangentAtPointDefinition`). Any face kind. A face out of range or a point not finite raises `BuildError`.

```python
solid.frame_through_edges(edge_a: 'Edge | int', edge_b: 'Edge | int') -> Frame
```
The plane through straight edges `edge_a` and `edge_b`, crossing or parallel (Fusion's `TwoEdgesDefinition`): origin `edge_a`'s start, x along it. Curved edges, two edges on one line or skew edges raises `BuildError`.

```python
solid.frame_normal_to_edge(edge: 'Edge | int', length: float) -> Frame
```
The plane square to edge `edge` at `length` along it from its start: origin there, z the edge's tangent (NX's datum plane on a curve, SOLIDWORKS' normal-to-curve plane). A length off the edge raises `BuildError`.

```python
solid.axis_of_face(face: int) -> Ray
```
The axis of a cylindrical, conical, toroidal or revolved face, as a `Ray`: a point on it and its unit direction. Any other kind raises `BuildError`.

```python
solid.axis_of_edge(edge: 'Edge | int') -> Ray
```
A straight edge's line (its start and direction), or a circular or elliptical edge's normal through its centre, as a `Ray`. Any other curve raises `BuildError`.

```python
solid.axis_normal(face: int, point: Point3) -> Ray
```
The outward normal of face `face` where it comes nearest `point`, as a `Ray` from that point.

```python
solid.point_edge_edge(edge_a: 'Edge | int', edge_b: 'Edge | int', tolerance: 'float | None' = None) -> tuple[float, float, float]
```
Where edges `edge_a` and `edge_b` meet: two straight edges' lines, within `tolerance` (`None`: the solid's effective tolerance) of each other, at the middle of their nearest points; any other pair where the edges themselves meet within it, the first along `edge_a`. Parallel lines or edges that do not meet raises `BuildError`.

```python
solid.point_edge_plane(edge: 'Edge | int', frame: 'FrameLike') -> tuple[float, float, float]
```
Where edge `edge` crosses the plane of `frame`: a straight edge's line, any other edge's first crossing along it. A line parallel to the plane or an edge that does not reach it raises `BuildError`.

```python
solid.point_centre(edge: 'Edge | int') -> tuple[float, float, float]
```
The centre of a circular or elliptical edge. Any other curve raises `BuildError`.

```python
solid.shells: list[Shell]  (property)
```
The solid's shells, each a `Shell`: a set of faces joined through shared edges, numbered by their lowest face. `kind` is `"outer"` (closed, enclosing volume), `"void"` (closed, a cavity inside an outer shell) or `"open"` (it has a naked edge: a sheet, or a skin with a hole). A wire body has none.

```python
solid.face_shell(face: int) -> int
```
The index of the shell face `face` lies on, as `Solid.shells` numbers them. A face out of range raises `BuildError`.

```python
solid.face_loops(face: int) -> list[Loop]
```
The loops that bound face `face`, in the order the solid stores them (the first is not always the outer one), each a `Loop`: its `kind`, its `Coedge`s along the walk and the edges round it. A face out of range raises `BuildError`.

```python
solid.edge_vertices(edge: 'Edge | int') -> list[int]
```
The vertex rows on edge `edge`, in order along it: its start, any joints where it is stored as pieces, its end (a closed edge gives its one vertex once). An edge out of range raises `BuildError`.

```python
solid.vertex_edges(vertex: int) -> list[int]
```
The edge rows that have vertex `vertex` on them, ascending — the same incidence `Query.of()` uses. A vertex out of range raises `BuildError`.

```python
solid.face_flags(face: int) -> FaceFlags
```
Face `face`'s flags, as a `FaceFlags`: periodic in `u` or `v` and the period, reversed against its surface, the cap it lies on, a side of its parameter box collapsed to a point. A face out of range raises `BuildError`.

```python
solid.edge_flags(edge: 'Edge | int') -> EdgeFlags
```
Edge `edge`'s flags, as an `EdgeFlags`: closed, a seam, how many faces it borders, degenerate. An edge out of range raises `BuildError`.

```python
solid.face_edges(face: int) -> list[int]
```
The edge rows bounding face `face`, ascending, each once whatever loop it is on. A face out of range raises `BuildError`.

```python
solid.face_adjacent_faces(face: int) -> list[int]
```
The faces sharing an edge with face `face`, ascending, the face itself left out (a face meeting itself across a seam does not count). A face out of range raises `BuildError`.

```python
solid.vertex_faces(vertex: int) -> list[int]
```
The faces with vertex `vertex` on one of their edges, ascending. A vertex out of range raises `BuildError`.

```python
solid.coedge_partners(face: int, loop: int, coedge: int) -> list[tuple[int, int, int]]
```
The coedges partnering coedge `coedge` of loop `loop` of face `face` — the other coedges on its edge — each as its `(face, loop, coedge)` numbers, as `Solid.face_loops()` numbers them, in that order. A mated edge's coedge has one partner, running the other way (a seam's is on its own face); a naked edge's coedge and a singular one have none; a non-manifold edge's several. A face, loop or coedge out of range raises `BuildError`.

```python
solid.topology_collect(what: 'str | int', under: 'str | int' = 'solid', index: int = 0) -> list[int] | list[tuple[int, ...]]
```
Every `what` under the `under` numbered `index`, ascending, each once: the topology kinds are solid, lump, shell, face, loop, coedge, edge and vertex (codes 0 to 7, a `TopoKind` where the language has the type). `under` is the solid (`index` ignored), a lump, a shell or a face, and `what` a kind below it: `topology_collect(face, shell, 1)` is the faces of shell 1. A lump, shell, face, edge or vertex comes back as its number; a loop as its `(face, loop)`, a coedge as its `(face, loop, coedge)`, as `Solid.face_loops()` numbers them. A `what` not below `under`, an `under` that is a loop, coedge, edge or vertex, or an `index` out of range raises `BuildError`.

`what` and `under` are the words or their codes; `under` left out is `"solid"`. A row is an `int`, or a tuple for a loop or a coedge.

```python
solid.faces_same_surface(face: int, other: 'Solid', other_face: int) -> bool
```
Whether face `face` of this solid and face `other_face` of `other` lie on the same surface — a plane whichever way it faces, a cylinder by its axis and radius whatever its seam — overlapping or not. A face out of range raises `BuildError`.

```python
solid.faces_coincident(face: int, other: 'Solid', other_face: int) -> bool
```
Whether face `face` of this solid and face `other_face` of `other` are coincident: on the same surface and overlapping over some area. Faces of one plane that only touch along an edge, or lie apart, are not. A face out of range raises `BuildError`.

```python
Solid.face_from_surface(kind: 'str | int', values: 'Iterable[float]', loops: 'Iterable[Iterable[NurbsCurve]]', tolerance: 'float | None' = None) -> Solid
```
A one-face sheet on an analytic surface — `kind` `"plane"`, `"cylinder"`, `"cone"`, `"sphere"` or `"torus"` (or its code 0 to 4) and fourteen numbers: a frame (origin, x, y, z axes: twelve), then `a` and `b` — a cylinder's or a sphere's radius and 0; a cone's radius at the origin and its half-angle (radians); a torus's major and minor radii; a plane's two 0, as `Solid.face_geometry()` reads them. `loops` bound it: lists of `NurbsCurve`s in space, the outer loop first and the rest holes, each loop closed and every curve lying on the surface within `tolerance` (`None`: the effective tolerance). Curves may run either way; each loop is chained in the order given. A face reads counter-clockwise round its outer loop, seen from the surface's normal, along that normal; clockwise, reversed. No loops, a loop that does not close, a curve off the surface, a hole outside the outer loop or a bad tolerance raises `BuildError`, the message naming the loop and curve.

```python
Solid.face_from_nurbs(surface: 'NurbsSurface', loops: 'Iterable[Iterable[NurbsCurve]]', tolerance: 'float | None' = None) -> Solid
```
The same on a `NurbsSurface`: the loops are curves in space lying on it. raises `BuildError` as `Solid.face_from_surface()` does.

```python
Solid.face_from_face(solid: 'Solid', face: int, loops: 'Iterable[Iterable[NurbsCurve]]', tolerance: 'float | None' = None) -> Solid
```
The same on the surface face `face` of `solid` lies on, whatever its kind — revolutions and extrusions included. This is how a solid is taken apart and rebuilt face by face: each loop's `Solid.coedge_curve`s are curves on that surface. The new face is bounded by `loops`, not by the old face's own edges.

```python
Solid.face_from(surface, loops: 'Iterable[Iterable[NurbsCurve]]', tolerance: 'float | None' = None) -> Solid
```
One name for the three: a one-face sheet on `surface`, given as an analytic kind and numbers, a `NurbsSurface`, or a solid and a face, bounded by `loops`.

```python
Solid.edge_from(curve: 'NurbsCurve', t0: float, t1: float) -> Solid
```
A wire body of one edge: `curve` from parameter `t0` to `t1`, either order, within its domain. A wire body has edges and vertices and no faces: its edge is row 0 and its ends vertex rows 0 and 1 (one where the piece closes). Booleans, `Solid.mass()` and the writers refuse it. A parameter off the curve raises `BuildError`.

```python
Solid.wire_from(curves: 'Iterable[NurbsCurve]', tolerance: 'float | None' = None) -> Solid
```
A wire body of `curves`, one edge each over its whole domain; ends within `tolerance` (`None`: the effective tolerance) of each other are welded into one vertex. The curves need not chain: a wire body may branch or be several pieces. No curves or a bad tolerance raises `BuildError`.

```python
Solid.solid_from_faces(sheets: 'Iterable[Solid]', tolerance: 'float | None' = None) -> Solid
```
`sheets` — one-face sheets, or any sheets — sewn into one closed solid: each turned where its facing disagrees with the sheets it borders, then joined as `Solid.join_sheets()` does at `tolerance`. Faces keep their colours. A result that does not close raises `BuildError`, naming the edges left unpaired and the sheet each came from (`solid_from_faces: 3 edges are unpaired: (sheet 0 edge 2), ...`), as do no sheets and a wire body among them.

```python
Solid.shell_from_faces(sheets: 'Iterable[Solid]', tolerance: 'float | None' = None) -> tuple[Solid, JoinReport]
```
`Solid.join_sheets()` under the name other kernels use: `sheets` sewn into one body that need not close, beside the `JoinReport`.

```python
solid.thickness_at_face(face: int, at: Point3 | None = None, *, maximum, tolerance=0.01) -> FaceThickness | None
```
How thick this solid's walls are at face `face`, as a `FaceThickness`, on a `ThicknessGauge` of this solid alone built at `tolerance` (0.01 by default), asked `ThicknessGauge.thickness_at_face()` once and freed: at `at`'s foot on the face, or with no `at` over the face's vertices. `maximum` has no default. `None` where nothing on the face reads within `maximum`, or `at`'s foot lies off the face. A face past the end, an `at` not finite, `maximum` not positive and finite, or a `tolerance` not positive and finite raises `BuildError`.

```python
solid.bounds_box(tolerance: 'float | None' = 0.05) -> Box
```
This solid's `Box` at `tolerance` (0.05 by default): its boolean mesh, padded by twice that — the broad phase's own bound, cheaper to move and to test against another than the solid itself. `Collider` builds one of these per part at construction. A tolerance not positive and finite, or a solid that meshes to nothing, raises `BuildError`.

```python
solid.face_tree() -> RTree
```
An `RTree` over this solid's faces: one entry per face, its id the face index the other face calls take, its box holding the face — the box the boolean's broad phase pairs faces by (an analytic face's exact bound, another face's boolean mesh padded), grown by a thousandth of the solid's extent. Ask it which faces a box meets, which a ray passes, or which are near a point, then test those faces themselves. A solid with no faces gives an empty tree; a face that cannot be boxed raises `BuildError`.

#### Naming

```python
solid.named(name: str) -> Solid
```
This solid, named `name`. The name rides through an operation with exactly one source solid (`place`, `translate`, `rotate`, `mirror`, `scaled`, `coloured`, `edges_coloured`, `fillet`, `chamfer`, `shell`, `thicken`, `face_sheet`, `drop_faces`, `lump`, `trim`, `split_by_plane`, `split_by_profile`, `push_pull`, and so on) and is dropped by one with two or more sources (`join`, `cut`, `common`, `split_sheet`, `split`) and by a fresh primitive or sweep. It is what `Assembly.place()` defaults a placement's own name to, and the product name a lone named solid gets written into STEP (`Solid.step()`/`Solid.step_text()` — SAT and OCCT `.brep` have no product name to set). An empty name raises `BuildError`.

```python
solid.name: str | None  (property)
```
This solid's name, or none, as `Solid.named()` set it, kept or dropped by whatever built this solid.

#### Material and outside style

```python
solid.with_material(material: str) -> Solid
```
This solid made of `material` — a name, written into STEP as the product's `MATERIAL_DESIGNATION`. Kept by every operation as the solid's colour is: a move keeps it, and a boolean's result is made of its first solid's. Writing it moves `Solid.step()`'s default schema to AP242; a named schema without the entity writes the solid without it, as it does a colour. A reader takes it back as the node's `Material` property. A blank material raises `BuildError`.

```python
solid.material: str | None  (property)
```
What this solid is made of, or none, as `Solid.with_material()` set it.

```python
solid.style(location: 'str | None' = None, identification: 'str | None' = None) -> Solid
```
This solid drawn in a style defined outside the file: `identification` the style's name in the library at `location` — a MaterialX or MDL file and a material in it, say. Either may be left out, not both. Written into STEP as an `EXTERNALLY_DEFINED_STYLE` beside the solid's colour, which a reader without the library draws instead (AP242 or AP214: the default schema moves to AP242); a reader takes it back as the node's `ExternalStyle.Location` and `ExternalStyle.Identification` properties. Kept by operations as `Solid.with_material()`'s material is. A style naming neither raises `BuildError`.

```python
solid.style_location: str | None  (property)
```
Where this solid's outside style lives (`Solid.style()`'s `location`), or none.

```python
solid.style_identification: str | None  (property)
```
This solid's outside style's name in its library (`Solid.style()`'s `identification`), or none.

#### Ids and history

```python
solid.track() -> Solid
```
This solid tracked: its faces numbered 1 to n in face order and its edges 1 to m in `Solid.edge_rows`' order, each its own origin. Tracking rides on from here: a verb on a tracked solid gives a tracked result, each face keeping the id of the input face it lies on and naming that face as its origin. **Tracking is opt-in** because it is not free: after every verb the result's faces are matched to the inputs' faces, which measured on some 2,400 real bodies costs 47% (a split) to 287% (a fillet) of the verb's own time at the median. An untracked solid pays nothing. A tracked solid comes back as it is.

```python
solid.is_tracked: bool  (property)
```
Whether this solid carries face and edge ids: it was `Solid.track()`, made from a tracked solid, or given an attribute.

```python
solid.face_id(face: int) -> int | None
```
Face `face`'s id, `None` where this solid is untracked. An id stays with its face through every verb that keeps the face — a move, a boolean, a fillet of another edge — so it names "the same face, through my edits" within a session. A piece split off, a later operand's face whose id an earlier one already has, and a face on no input get fresh ids, the same run after run.

**Ids and references answer different questions.** Ids are not written to files and mean nothing on a model built again from scratch or read back: there, find a face by what it is with `Solid.face_ref()` and `Solid.find_face()` (an edge with `Solid.edge_ref()`, a vertex with `Solid.vertex_ref()`). A face the solid does not have raises `BuildError`.

```python
solid.face_with_id(id: int) -> int | None
```
The face whose id is `id`, `None` where no face has it — an untracked solid, or a face a verb deleted.

```python
solid.face_origins(face: int) -> list[tuple[int, int]]
```
The input faces face `face` came from, as `(operand, id)` pairs: the operand the input's index in the verb's operand order (a boolean's target 0, its tool 1), the id that input face's `Solid.face_id()`. The face it lies on most comes first. Empty for a face the verb generated (a fillet's round, the faces a split cuts) and on an untracked solid; more than one for a face merged from several (a join with `merge`). A face the solid does not have raises `BuildError`.

```python
solid.edge_id(edge: int) -> int | None
```
Edge `edge`'s id (an index into `Solid.edge_rows`), as `Solid.face_id()`.

```python
solid.edge_with_id(id: int) -> int | None
```
The edge whose id is `id`, `None` where no edge has it.

```python
solid.edge_origins(edge: int) -> list[tuple[int, int]]
```
The input edge edge `edge` lies on, as `Solid.face_origins()`: one `(operand, id)`, or none for a new edge. Edges merged from several are not seen.

```python
solid.history(*inputs) -> History
```
What the verb that made this solid did to the faces of `inputs`, passed in its operand order (`a.cut(b).history(a, b)`), as a `History`: which input faces were kept, modified (split, merged or renumbered), or deleted, and which faces were generated. Read off this solid's ids and origins alone, so it costs no geometry. An untracked solid or input, or an origin naming an operand past the inputs, raises `BuildError`.

```python
solid.edge_history(*inputs) -> History
```
`Solid.history()` for the edges, by edge id.

#### Attributes

```python
solid.attributes: _abc.Mapping[str, str]  (property)
```
This solid's attributes: text keys and values, read-only, in key order. A solid's attributes go with it through every verb (a verb's result takes its first operand's), and they are the only attributes written to files: `Solid.step()` writes them as STEP user-defined attributes. Face attributes stay in memory.

```python
solid.attribute(key: str) -> str | None
```
Attribute `key`, `None` where this solid has none.

```python
solid.with_attribute(key: str, value: 'str | float | AttributeValue') -> Solid
```
This solid with attribute `key` set to `value`, over any it had: a new solid, tracked if this one was not. Keys are text with no NUL. A value is text, or a typed `AttributeValue` — a number, a point or a vector — which every reader of text sees in its text form: a number as JSON writes it (`2.5`), a point or a vector as a JSON list (`[1,2,3]`). An empty key or a number that is not finite raises `BuildError`.

```python
solid.with_attributes() -> Solid
```
This solid with every attribute given set, in key order.

```python
solid.without_attribute(key: str) -> Solid
```
This solid without attribute `key`: a new solid, equal to this one where it had none.

```python
solid.properties: _abc.Mapping[str, Any]  (property)
```
This solid's part properties, read-only, in key order: text, numbers and dates. The standard keys are `part_number`, `name`, `description`, `revision`, `material` and `vendor`; any other key is a custom one. They are the part's identity: they go with it through every verb (a boolean takes its first operand's), are written to STEP on the part's product (the part number its id, the revision its formation, every property a typed product property) and to `.3dm` as user text `part:<key>`, and come back when either file is opened. In a bill of materials `bom` (0 or `false`) leaves the part out and `mass` declares its mass; `density`, or a known `material`, gives its density there and in `Assembly.mass_properties()`. Attributes stay free text; properties are typed part data.

```python
solid.with_property(key: str, value) -> Solid
```
This solid with part property `key` set to `value` — text, a number or a date — over any it had: a new solid, tracked if this one was not. An empty key, a number not finite or a date that is not a calendar day raises `BuildError`, starting `with_property:`.

```python
solid.with_properties(properties: 'Mapping[str, Any] | None' = None) -> Solid
```
This solid with every property given set, in key order.

```python
solid.without_property(key: str) -> Solid
```
This solid without part property `key`: a new solid, equal to this one where it had none.

```python
solid.face_attributes(face: int) -> _abc.Mapping[str, str]
```
Face `face`'s attributes, read-only, in key order. A face's attributes follow its id: kept through a verb, and copied to every face that names it as an origin, so each piece of a split face has its parent's. They stay in memory: no file carries them. A face the solid does not have raises `BuildError`.

```python
solid.face_attribute(face: int, key: str) -> str | None
```
Face `face`'s attribute `key`, `None` where it has none.

```python
solid.with_face_attribute(face: int, key: str, value: 'str | float | AttributeValue') -> Solid
```
This solid with face `face`'s attribute `key` set to `value` — text or a typed `AttributeValue`, as `Solid.with_attribute()` takes it: a new solid, tracked if this one was not. Refused as `Solid.with_attribute()` is, and for a face the solid does not have.

```python
solid.with_face_attributes(face: int) -> Solid
```
This solid with every attribute given set on face `face`, in key order.

```python
solid.without_face_attribute(face: int, key: str) -> Solid
```
This solid without face `face`'s attribute `key`: a new solid, equal to this one where the face had none.

```python
solid.attribute_value(key: str) -> AttributeValue | None
```
Attribute `key` as its typed `AttributeValue` — text, a number, a point or a vector — `None` where this solid has none. `Solid.attribute()` reads the same attribute as text.

```python
solid.face_attribute_value(face: int, key: str) -> AttributeValue | None
```
Face `face`'s attribute `key` as its typed `AttributeValue`, `None` where it has none. A face the solid does not have raises `BuildError`.

```python
solid.edge_attributes(edge: 'Edge | int') -> _abc.Mapping[str, AttributeValue]
```
Edge `edge`'s attributes, read-only, in key order, each an `AttributeValue`. Edge attributes ride through verbs as face attributes do: each piece of a split edge has its parent's, and an edge merged from several keeps the one its id came from. They stay in memory. An edge the solid does not have raises `BuildError`.

```python
solid.edge_attribute(edge: 'Edge | int', key: str) -> AttributeValue | None
```
Edge `edge`'s attribute `key`, an `AttributeValue`, `None` where it has none.

```python
solid.with_edge_attribute(edge: 'Edge | int', key: str, value: 'str | float | AttributeValue') -> Solid
```
This solid with edge `edge`'s attribute `key` set to `value` — text or a typed `AttributeValue`: a new solid. Refused as `Solid.with_attribute()` is, and for an edge the solid does not have.

```python
solid.without_edge_attribute(edge: 'Edge | int', key: str) -> Solid
```
This solid without edge `edge`'s attribute `key`: a new solid, equal to this one where the edge had none.

```python
solid.vertex_attributes(vertex: int) -> _abc.Mapping[str, AttributeValue]
```
Vertex `vertex`'s attributes, read-only, in key order, each an `AttributeValue`. Through a verb a vertex's attributes go to the vertex at its place in the result, and are dropped where no vertex is there any more. They stay in memory. A vertex the solid does not have raises `BuildError`.

```python
solid.vertex_attribute(vertex: int, key: str) -> AttributeValue | None
```
Vertex `vertex`'s attribute `key`, an `AttributeValue`, `None` where it has none.

```python
solid.with_vertex_attribute(vertex: int, key: str, value: 'str | float | AttributeValue') -> Solid
```
This solid with vertex `vertex`'s attribute `key` set to `value` — text or a typed `AttributeValue`: a new solid. Refused as `Solid.with_attribute()` is, and for a vertex the solid does not have.

```python
solid.without_vertex_attribute(vertex: int, key: str) -> Solid
```
This solid without vertex `vertex`'s attribute `key`: a new solid, equal to this one where the vertex had none.

#### PMI

```python
solid.pmi: list[Pmi]  (property)
```
This solid's PMI — datums, dimensions, geometric tolerances and notes on its faces and edges — each a `Pmi` with the fields `Scene.pmi`'s have, but for the node: a target is (element, index, side), the face's index on this solid or the edge's index in `Solid.edge_rows`, and `polylines` is empty (the drawn presentation stays the file's). Authored with `Solid.with_datum()`, `Solid.with_dimension()`, `Solid.with_tolerance()` and `Solid.with_note()`, or taken from a file by `Solid.from_node()`. Every verb that carries face and edge ids carries the items: a target follows its face onto every output face lying on it, so a hole cut through a toleranced face leaves the tolerance on what is left of the face, and an item whose every target is gone is dropped.

```python
solid.with_datum(face: int, label: str) -> Solid
```
This solid with datum `label` — capital letters, `"A"`, `"AB"` — on face `face`: a new solid, tracked if this one was not. A face past the solid's, a label not capital letters, or a letter the solid's datums already use raises `BuildError`.

```python
solid.with_dimension(type: str, faces=(), edges=(), origin_count: int = 0, value: float = 0.0, lower: 'float | None' = None, upper: 'float | None' = None) -> Solid
```
This solid with a dimension of class `type` — a size (`"diameter"`, `"radius"`, `"thickness"`, `"angular_size"`, ...) or a location (`"linear_distance"`, `"angular_location"`, ...) — on `faces` and `edges` (indices), nominal `value` and the signed deviations `lower` and `upper` (`None`: no bound): lengths in the solid's units, an angular class's in radians. A location's first `origin_count` targets, faces then edges, are its origin (side 0) and the rest its other end (side 1). An unknown class, no target, a face or edge past the solid's, an `origin_count` past the targets or given for a size, a negative value, or `lower` above `upper` raises `BuildError`.

```python
solid.with_tolerance(type: str, faces=(), edges=(), value: float = 0.0, datums=(), modifiers=()) -> Solid
```
This solid with a geometric tolerance of class `type` (`"flatness"`, `"position"`, `"perpendicularity"`, `"surface_profile"`, ...) on `faces` and `edges`: zone `value` in the solid's units, its datum reference frame `datums` in compartment order (`"A"`; a common datum `"A-B"`; a reference's modifiers in parentheses, `"A(M)"`) and its `modifiers` (`"M"`, `"diameter_zone"`, ...). An unknown class, no target, a face or edge past the solid's, a datum letter the solid has no datum for, a blank modifier, or a negative zone raises `BuildError`.

```python
solid.with_note(faces=(), edges=(), text: str = '') -> Solid
```
This solid with a note saying `text` on `faces` and `edges`, or, with neither, on the solid as a whole. A blank text, or a face or edge past the solid's, raises `BuildError`.

```python
solid.without_pmi(index: int) -> Solid
```
This solid without PMI item `index` (its position in `Solid.pmi`). An index past the items, or a datum a tolerance of the solid still names (remove the tolerance first), raises `BuildError`.

```python
solid.with_pmi_unit(index: int, area: str = '', size: 'float | None' = None, second: 'float | None' = None) -> Solid
```
This solid with tolerance `index`'s zone held per unit: per unit length where `area` is empty, else per unit area — `"square"` (`size` its side), `"rectangular"` (`size` by `second`) or `"circular"` (`size` its diameter) — in the solid's units; `size` `None` makes the zone the whole feature's again. The callout then writes the unit after the zone (`⏥ 0.05/25×25`) and a STEP file writes it as AP242's per-unit tolerance; `Solid.from_node()` keeps a read file's. An index past the items or not a tolerance, an unknown area, a size not finite and positive, or a `second` for anything but a rectangle (or none for one) raises `BuildError`.

```python
solid.pmi_views: list[PmiView]  (property)
```
This solid's saved views, each a `PmiView`: a named camera in the solid's own frame and units, its section planes, and the items of `Solid.pmi` it shows. Authored with `Solid.with_pmi_view()`, or taken from a file by `Solid.from_node()` (each view showing the items kept). A move moves them with the solid; every other verb keeps them, each showing the items still on the solid, renumbered as `Solid.pmi` is. A STEP file writes them as AP242 saved views.

```python
solid.with_pmi_view(name: str, eye: Point3, direction: Point3, up: Point3, *, perspective=False, view_plane_distance=0.0, window_width=0.0, window_height=0.0, front_clip=None, back_clip=None, clip_planes=(), items=()) -> Solid
```
This solid with a saved view added after its others: a camera called `name` at `eye` looking along `direction` with `up` up on the screen, in the solid's own frame and units; a perspective (central) or parallel projection; the view plane `view_plane_distance` from the eye and the view window `window_width` by `window_height` on it; the front and back clipping distances from the eye (`None` where it does not clip); section planes, each a point and a normal, the model kept on the side each normal points away from; and the items it shows, positions in `Solid.pmi`. A number not finite, a zero direction, up or normal, up along the direction, a negative distance or window side, or an item past the solid's raises `BuildError`.

```python
solid.without_pmi_view(index: int) -> Solid
```
This solid without saved view `index` (its position in `Solid.pmi_views`). An index past the views raises `BuildError`.

#### Edge and vertex references

```python
solid.edge_ref(edge: int) -> tuple[float, ...]
```
Edge `edge` (an index into `Solid.edge_rows`) by what it is, fifteen numbers: its kind (line 0, circle 1, ellipse 2, B-spline 3, other 4), its midpoint (x, y, z), its unit tangent there (x, y, z), its length, the outward normals there of the two faces meeting on it (x, y, z each; an open sheet's rim gives its one face's twice), and its span — how far from the midpoint `Solid.find_edge()` may look on a resized solid. `Solid.face_ref()`'s twin, for a feature made on an edge: unlike an id it survives a rebuild. An edge past the table, or one with no length, raises `BuildError`.

```python
solid.find_edge(edge_ref: Sequence[float], tolerance: 'float | None' = 0.001) -> int | None
```
The edge a reference from `Solid.edge_ref()` refers to: of the edges of that kind passing within `tolerance` of its midpoint and running the same way, the one of nearest length; where none does (the solid was resized), the edge of that kind running the same way between faces facing the same two ways — the only one, or the one clearly nearest, no farther than the span. `None` where the edge is gone. A malformed reference, or a tolerance not positive, raises `BuildError`.

```python
solid.vertex_count: int  (property)
```
How many vertices this solid has: its edges' ends, welded, in the order `Solid.vertex_ref()` and `Solid.find_vertex()` index.

```python
solid.vertex_ref(vertex: int) -> tuple[float, float, float]
```
Vertex `vertex` by where it is: (x, y, z). A vertex the solid does not have raises `BuildError`.

```python
solid.find_vertex(vertex_ref: Sequence[float], tolerance: 'float | None' = 0.001) -> int | None
```
The vertex nearest `vertex_ref` — a `Solid.vertex_ref()`, or any point picked — within `tolerance`; `None` where no vertex is that near. A point that is not three finite numbers, or a tolerance not positive, raises `BuildError`.

#### Colour

```python
solid.coloured(colour: Colour, face: int | None = None) -> Solid
```
A new solid coloured (r, g, b), each 0..1, `"#rgb"`, `"#rrggbb"` or a CSS colour name — or, given a face (Go: `ColouredFace`), just that face, whose colour then wins over the solid's. What is made from a coloured solid inherits: a move keeps every colour; a boolean, fillet, chamfer or shell gives each face the colour of the input face it lies on (a cut's bore takes the tool's), and a new face — a round, a shell's inner wall — the solid's. `Solid.step()` and `write_step` write the colours as STEP styling (AP242; a named schema that lacks styling writes the solids bare), and a solid's colour reads back as `Node.colour`.

```python
solid.colour: tuple[float, float, float] | None  (property)
```
The solid's own colour as (r, g, b), or none.

```python
solid.face_colour(face: int) -> tuple[float, float, float] | None
```
A face's colour as drawn: its own, else the solid's, else none.

```python
solid.edges_coloured(colour: Colour, edges: Iterable[Edge | int] | None = None) -> Solid
```
A new solid with its edges coloured (r, g, b), `"#rgb"`, `"#rrggbb"` or a CSS colour name: every edge, or, given `edges` (as `Solid.fillet()` takes them: `Edge` records or indices), just those, whose colour then wins over the all-edges one — an empty list colours none. Inherited as face colours are: a move keeps every edge colour; a boolean, fillet, chamfer or shell gives each edge the colour of the input edge it lies on, and a new edge (a cut's rim, a round's edges) the all-edges colour. `Solid.step()` and `write_step` write them as STEP `CURVE_STYLE` styling, which the reader reads back as `Node.edge_colours`.

```python
solid.edge_colour(edge: Edge | int) -> tuple[float, float, float] | None
```
An edge's colour as drawn: its own, else the solid's edge colour, else none.

```python
solid.brep(path: FilePath) -> None
```
Write this solid as an OCCT `.brep` file; see `write_brep`.

```python
solid.document_body() -> dict[str, Any]
```
This solid as a `Document`'s `solid.body` node holds it: the kernel's own B-rep as a record of its tables (surfaces, curves, trims, loops, faces), every number as it is, and its colours (the solid's, each face's and each edge's), so the node gives back exactly this solid, drawn as it was. What `Document.add_solid()` puts in a document.

#### From files

```python
Solid.open(path: FilePath, body: int | None = None) -> Solid
```
The body a CAD file holds, as a solid: STEP (AP203/214/242), ACIS `.sat`, Parasolid `.x_t`/`.x_b`, Rhino `.3dm`, OCCT `.brep`, IGES, IFC or OpenSCAD (an exact B-rep where the reader carries the kernel), read where it draws, in the file's own units and axes. A file drawing several bodies opens as their `Solid.compound()` (each body one of its `Solid.lumps()`); `body` (0-based, in drawing order) picks one, `Solid.open_all()` gives them apart. Each body is named and coloured as its node is where the file gives them (`Solid.name`, `Solid.colour`), as `Solid.from_node()` gives it; the file's per-face colours are not carried. A file of several bodies opens as one compound with no name, each body's faces in its colour. What such a solid can do is what its geometry allows: fillet and chamfer want line and circle edges; booleans take any surface, but new edges traced on a free-form face are not always writable back to STEP; and every verb meshes its operands first, so its cost grows with the body's face count. Reads through the reader library, which must be from the same release.

```python
Solid.open_all(path: FilePath) -> list[Solid]
```
Every body a CAD file draws, as solids placed where it draws them: one per placement, so a part placed twice is two solids, each named and coloured as `Solid.open()` says.

```python
Solid.from_mesh(positions: 'Iterable[Point3] | Iterable[float] | numpy.ndarray', indices: 'Iterable[tuple[int, int, int]] | Iterable[int] | numpy.ndarray', *, weld_tolerance=0.0, angle_tolerance=0.0, distance_tolerance=0.0, mode='prismatic') -> tuple[Solid, FromMeshReport]
```
A triangle mesh — `positions` (three numbers a vertex) and `indices` (three a triangle) — as a solid and a `FromMeshReport`: OCCT's `BRepBuilderAPI_MakeShapeOnMesh`, Rhino's `Brep.CreateFromMesh`, Fusion's faceted `MeshConvertFeatures`. Vertices within `weld_tolerance` are welded (default `1e-6` times the bounding-box diagonal) and every triangle edge two triangles share becomes one B-rep edge. A watertight, orientable mesh comes back as a **closed solid**: stray triangles reoriented to agree with their neighbours, each shell turned outward (or inward, where it lies inside another: a void), so the volume is positive. Anything else comes back as an **open shell**, the report saying why — its holes, boundary edges and edges three or more triangles share — rather than guessing. `mode` says how far the triangles are grouped. `planes`: neighbouring triangles whose normals agree within `angle_tolerance` (radians, default 1 degree) and that lie on one plane within `distance_tolerance` (default `1e-5` times the diagonal) become one planar face, with inner loops for holes and straight runs of its outline as single line edges, its vertices snapped onto the planes they lie on: a box's mesh is 6 faces and 12 edges, and curved regions stay faceted. `prismatic` (the default) merges the planes the same way and fits the curved regions with cylinders, cones, spheres and tori, what fits nothing staying faceted; it is never worse than `planes`, whose body comes back where its own is not closed while the mesh was, holds the mesh's volume less well, or has more faces. `faceted` gives one face per triangle, as OCCT. No triangles, an index out of range, a coordinate that is not finite, a negative tolerance or an unknown mode raises `BuildError`.

```python
Solid.from_equation(x: str, y: str = '0', z: str = '0', u: 'tuple[float, float]' = (0.0, 1.0), v: 'tuple[float, float]' = (0.0, 1.0), params: 'dict[str, float] | None' = None, tolerance: 'float | None' = 0.001, degree: int = 3, closed: 'bool | None | tuple[bool | None, bool | None]' = None, max_points: 'int | None' = None, frame=None, vars: 'tuple[str, str]' = ('u', 'v'), thickness: float = 0.0) -> tuple[Solid, EquationSurfaceReport]
```
The solid a surface from formulas bounds, beside the fit's `EquationSurfaceReport`: NX's body by equation. The surface is `NurbsSurface.from_equation()`'s; one closed both ways (a torus, a twisted ring), or closed one way with poles at both ends of the other (a sphere), is the solid's whole boundary, turned to face out. An open one is thickened by `thickness` along its normal (against it where negative): the offset fitted from the formulas, the open sides walled. Its `Solid.fit_error` is the fit's. `NurbsSurface.from_equation()`'s refusals, and an open surface with no thickness (`the surface is open along u and v: give a thickness to make it a solid`), raises `BuildError`.

```python
Solid.from_height(z: str, x: 'tuple[float, float]' = (0.0, 1.0), y: 'tuple[float, float]' = (0.0, 1.0), params: 'dict[str, float] | None' = None, tolerance: 'float | None' = 0.001, degree: int = 3, max_points: 'int | None' = None, base: float = 0.0) -> tuple[Solid, EquationSurfaceReport]
```
The solid between the height field `z` — a formula in `x` and `y` over the rectangle `x` = (`x0`, `x1`), `y` = (`y0`, `y1`) — and the plane `z = base`: the field's surface, four walls and a flat floor, beside the fit's `EquationSurfaceReport`. `NurbsSurface.from_height()`'s refusals, and a field that reaches the base, raises `BuildError`.

```python
Solid.from_implicit(f: str, bounds, voxel: float, params: 'dict[str, float] | None' = None, max_voxels: 'int | None' = None, mode: str = 'faceted') -> tuple[Solid, ImplicitReport]
```
The inside of the implicit field `f(x, y, z) < 0` in the box `bounds`, beside an `ImplicitReport`: the mesh `TriangleMesh.from_implicit()` makes, made a B-rep in `mode` as `Solid.from_mesh()` does (`faceted` by default, one face per triangle; `planes`; `prismatic`). `TriangleMesh.from_implicit()`'s refusals and an unknown mode raises `BuildError`.

```python
solid.lattice_infill_mesh(wall: float, cell: float, thickness: float, voxel: float, lattice: str = 'gyroid', max_voxels: 'int | None' = None) -> tuple[TriangleMesh, ImplicitReport]
```
This solid as a skin `wall` thick filled with a lattice: a triply periodic sheet `thickness` thick, one period every `cell` — `lattice` `gyroid` (the default), `schwarz_p` or `diamond` — meshed watertight at `voxel` as `TriangleMesh.from_implicit()` meshes, beside an `ImplicitReport`. The body's distance field is sampled from its own surface. A length that is not positive, a wall too thick for the body, a grid over `max_voxels` or an unknown lattice raises `BuildError`.

```python
solid.lattice_infill(wall: float, cell: float, thickness: float, voxel: float, lattice: str = 'gyroid', max_voxels: 'int | None' = None, mode: str = 'faceted') -> tuple[Solid, ImplicitReport]
```
`Solid.lattice_infill_mesh()`'s mesh made a B-rep in `mode`, as `Solid.from_mesh()` does, beside its `ImplicitReport`.

```python
Solid.from_mesh_node(node: 'cadaclysm.Node', *, weld_tolerance=0.0, angle_tolerance=0.0, distance_tolerance=0.0, mode='prismatic') -> tuple[Solid, FromMeshReport]
```
`Solid.from_mesh()` on a reader `Node`'s triangles — a loaded STL or OBJ, or any node with a mesh — in the node's own frame, not placed. Its double-precision mesh (`Node.mesh64`) is copied out first; the scene can be closed afterwards.

#### Output

```python
solid.mesh(tolerance: 'float | None' = 0.05) -> tuple[numpy.ndarray, numpy.ndarray, numpy.ndarray]
```
Triangles at `tolerance`: positions, normals (three floats a vertex) and indices. **In every wrapper that lends a view, views owned by a held tessellation** — valid for as long as you keep the view, whatever happens to the solid: meshed again at any tolerance, closed. Rust borrows the solid for the view's lifetime instead; Node and Godot copy. **A raw span, slice or buffer taken out of a view does not keep the view itself reachable in a collected language**: hold the view while you read one, and copy what must outlive it. The same rule as a FEM mesh's views, for the same reason. **A view pins its whole tessellation** — positions, normals, indices, edges, face counts, in both precisions — until the view itself is freed or collected, whichever the language uses; for data that must outlive the view, `copy()` it and drop the view.

Read-only numpy views owned by a held tessellation: neither meshing again at another tolerance nor the solid's `close()` touches them (copies under Pyodide).

```python
solid.show(tolerance: float = 0.05) -> None
```
Draw the solid with the viewer in use — in a terminal, the picture is left in the scrollback. Each face keeps its own colour (`Solid.face_colour()`: a colour of its own, else the solid's). Keywords: view= (front, back, left, right, top, bottom, iso), az=, el=, zoom=, up=, edges=, width=, height=, hint=, tolerance=. With the GPU library (`import cadaclysm.view.wgpu`) the drawing replaces what one shared window shows and stays live — at the REPL, in IPython and in Jupyter by themselves, in a script until it exits; `cadaclysm.view.View` draws several items or several windows.

```python
solid.step(path: FilePath, schema: Schema = None, unit: Unit = 'mm') -> None
```
Write this solid as a STEP file (AP203, or AP242 when coloured); see `write_step` for `schema` and `unit`.

```python
solid.step_text(schema: Schema = None, unit: Unit = 'mm') -> str
```
The same STEP file as text.

```python
solid.sat(path: FilePath, unit: Unit = 'mm') -> None
```
Write this solid as an ACIS SAT file; see `write_sat` for `unit`.

```python
solid.write_3dm(path: FilePath, unit: Unit = 'mm') -> None
```
Write this solid as a Rhino `.3dm`; see `write_3dm` for what it carries and `unit`.

```python
solid.svg(path: FilePath | None = None) -> str | None
```
This solid's wireframe as SVG, from a camera the keywords describe — `svg`'s own words, read by the library itself rather than a viewer. With `path`, writes the file and returns `None`; without, returns the SVG text. raises `BuildError` on a refused option or a failed write.

```python
solid.silhouette_beziers() -> Beziers
```
This solid's silhouette — the curves where its surfaces turn away from the eye, which no edge of it lies on, so a sphere has an outline here that its wireframe has none of — as rational cubic Béziers in double precision, from the camera the options describe: `Solid.svg()`'s own words, so the words that draw a picture ask about the same eye. `tolerance` is read as a fraction of the page's width, and nothing else in the options changes the curves; the line-set flags are not read. Exact Béziers where the surface has a closed silhouette form — sphere, cylinder, cone, extrusion — and for every other surface, a torus and a NURBS patch included, a straight-chord polyline carried as degree-1 Béziers: there is no spline fitter here, so a sphere's rim arrives as arcs and a torus's as chords.

The curves are in memory of the wrapper's own: the library's buffer is copied out and released before the call returns, so there is nothing to free and nothing that can dangle. A solid with no silhouette — one whose every face is planar, a cuboid's, since a plane has none from any eye — is an empty answer (`count` 0), not an error. The library clears its error slot as each call starts, so an empty answer leaves no message and a refusal leaves one; that is how the two are told apart, and why a failure from an earlier call cannot be mistaken for this call's empty answer. raises `BuildError` on a refusal — a refused option, say.

Takes `svg`'s keywords: `view`, `az`, `el`, `up`, `fov`, and `size` with `tolerance`, read as `tolerance / size[0]`; the line-set keywords are not read. Returns a `Beziers`: `points` of shape `(count, 4, 3)`, `weights` of shape `(count, 4)` and `count`, read-only arrays over a copy the wrapper owns, `copy()` for writable ones of your own. The empty answer is a `Beziers` that is falsey, with `count` 0 and `points` and `weights` both `None`, not empty arrays — the reader's convention for an empty Bézier answer, followed here; this is the only Bézier accessor in this module, so there is no sibling to compare it with.

```python
solid.close() -> None
```
Free the solid now. The garbage collector, or the language's scope, does it otherwise.

### Assembly

```python
class Assembly
Assembly(name: str)  # the constructor
```

A mutable tree of placements: a name, and zero or more solids or other assemblies placed in it at a frame. Unlike `Solid`, placing shares rather than copies — placing one assembly under another does not snapshot it, so a later placement on the shared one shows up wherever it already sits. Close it when done, or let the language's scope do it; see Lifetimes — closing an assembly does not free what was placed in it if that is still reachable from somewhere else.

```python
assembly.name: str  (property)
```
This assembly's own name, given when it was made.

```python
assembly.place(thing: 'Solid | Assembly', frame: FrameLike, name: 'str | None' = None) -> str
```
Place `thing` (a `Solid` or another `Assembly`) at `frame` in this assembly, called `name` — or, with `name` left out, `thing`'s own name (`Solid.name` for a solid, `"part"` for an unnamed one, or the placed assembly's own name), numbered past any already taken here (`"bolt"`, `"bolt 2"`, ...). `frame` must be right-handed and orthonormal, or the call raises `BuildError`. An explicit `name` already taken here raises `BuildError`. Placing an assembly that is this one, or anywhere above this one in the tree already, raises `BuildError` naming the cycle, since writing that out would never terminate. Returns the placement's name.

```python
assembly.link(name: str, placements: Iterable[str]) -> None
```
Declare a rigid link called `name` over `placements`: a list of names of placements of this assembly itself (not of assemblies placed in it — give those their own mechanism); in Python, Node and LuaJIT, a single name in place of the list is refused. A placed assembly in a link moves as one piece. An empty name, a name taken by another link here, no placements, a placement named twice, one this assembly does not have, or one already in another link raises `BuildError`, and the assembly is left as it was. Written as an AP242 kinematic link; a mechanism anywhere in the tree makes AP242 the default schema of `Assembly.step_text()`, and an explicit schema without the kinematic entities raises `BuildError`. A reader `Scene` reads it back as links and joints.

```python
assembly.joint(name: str, start: str, end: str) -> None
```
Connect this assembly's links `start` and `end`, kept in that order, as a joint called `name`. An empty name, a name taken by another joint here, a link this assembly does not have, a link joined to itself or a (start, end) pair already joined raises `BuildError`; the reverse pair is a different joint.

```python
assembly.pair(joint: str, kind: str, frame: FrameLike, end_frame: FrameLike | None = None, ranges: Iterable[Sequence[float | None] | None] | None = None, pitch: float | None = None) -> None
```
Give joint `joint` its pair: `kind` (one of `revolute`, `prismatic`, `cylindrical`, `screw`, `spherical`, `spherical_with_pin`, `planar`, `universal`, `homokinetic`, `pin_slot`, `fully_constrained` or `unconstrained`), the contact frame at rest, an optional `end_frame` (the frame the pair reaches at its rest values; `frame` itself, i.e. all-zero rest values, when left out), `ranges` (one entry per freedom of `kind`, each unbounded or a lower/upper pair; left out entirely for a kind that allows none), and `pitch` (required and non-zero for `screw`, refused for any other kind). An unknown or already-paired joint, an unknown kind, a bad pitch, ranges given where none are allowed or of the wrong length, a non-finite or inverted range, or an `end_frame` this kind's motion cannot reach (or reaches only outside a given range) raises `BuildError`, and the assembly is left as it was.

```python
assembly.pair_with(joint: str, kind: str, frame: FrameLike, end_frame: FrameLike | None = None, ranges: Iterable[Sequence[float | None] | None] | None = None, params: Iterable[float] = ()) -> None
```
`Assembly.pair()` with the kind's own numbers, `params`, in place of the pitch — for the coupled pairs: `kind` any kind `pair` takes, or `gear` or `rack_and_pinion`; `params` `[pitch]` for `screw`, `[pinion_radius]` for `rack_and_pinion`, `[radius_first, radius_second, ratio]` or those plus `[bevel, helical_angle]` (radians) for `gear` — the ratio the second link's rotation over the first's, signed, so two meshing external gears have a negative one — and none for any other kind. Written as AP242's `screw_pair`, `rack_and_pinion_pair` and `gear_pair` (whose `gear_ratio` is the ratio negated); a reader `Scene` gives them back as `Pair.kind_name` and `Pair.parameters`, and posing turns a coupled joint from its driver. A wrong number of parameters, a non-finite one, a zero pitch, radius or ratio, or anything `pair` refuses raises `BuildError`, and the assembly is left as it was.

```python
assembly.state(name: str, values: Mapping[str, Sequence[float]] | Iterable[tuple[str, Sequence[float]]]) -> None
```
Add a named state: the rows (Python: a mapping, or an iterable of (joint, values) pairs) set each named joint to its values, in that joint's pair's freedom order. An empty or duplicate name, no rows, an unknown joint, a joint set twice, a joint with no pair or none of its pair's freedoms, a row of the wrong length, or a non-finite or out-of-range value raises `BuildError`, and the assembly is left as it was.

```python
assembly.sequence(name: str, segments: Iterable[tuple[str, float, str]], seconds: bool = False) -> None
```
Add a named motion sequence over this assembly's states: `segments` are (state name, parameter, interpolation) rows, the interpolation one of `"undefined"`, `"discontinuous"`, `"synchronous"` or `"linear"`, and `seconds` writes the parameter's unit as the second. Closed or open is the last segment's interpolation: closed unless it is `"discontinuous"`. An empty or duplicate name, fewer than two segments, an unknown state, a non-finite or decreasing parameter, or an unknown interpolation raises `BuildError`, and the assembly is left as it was.

```python
assembly.base(link: str) -> None
```
Declare this assembly's base link. `link` naming no link of this assembly, or a base already declared, raises `BuildError` naming the link already there.

```python
assembly.pose(values: Mapping[JointKey, float | Sequence[float]] | Iterable[tuple[JointKey, float | Sequence[float]]] | None = None, state: JointKey | None = None, ground: str | None = None) -> Assembly
```
This assembly with its mechanism posed, as a new assembly; this one is left as it was. Each joint is named by its path — the placement names down the tree, then the joint's name, joined by `/` (`"drive FL/spin"`), a `/` or `\` inside a name escaped with `\` — or by its bare name, which means a joint of this assembly by that name, else the only joint of that name anywhere under it; each copy of a sub-assembly placed more than once poses on its own. Values are absolute, one per freedom of the joint's pair, radians for rotations and the assembly's units for translations. A state's path is applied first and overridden joint by joint; `ground` names one of this assembly's links to hold fixed (default: its base, else its busiest link). A sub-assembly no key reaches is shared with this one. An unknown or ambiguous key, a joint given twice, one without a pair, the wrong number of values, a value that is not finite or is outside its range, an unknown state or link, or a loop the pose leaves open raises `BuildError`. Whether the parts meet on the way from one pose to the next is `Assembly.swept_clash()`'s question.

```python
assembly.expand(placement: 'str | None' = None) -> int
```
Compound parts expanded into assemblies, as OCCT's XCAFDoc_Editor::Expand: a placed part whose body is several bodies sharing no edge becomes a sub-assembly named as the placement, holding one part a body, placed `"<placement> 1"`, `"<placement> 2"`, ... at the identity, so every body stays where it was. The placement keeps its name and frame, and every pair and link that names it. Paint follows each face; PMI, which names the whole part's faces, is left behind. `placement` names one of this assembly's placements; `None` expands every compound part in the whole tree. Returns how many placements were expanded (a part of one body is left). A name no placement has, or one that places an assembly, raises `BuildError`.

```python
assembly.rescale(factor: float) -> None
```
Every length in this assembly and every assembly placed under it times `factor`, about the origin, as OCCT's XCAFDoc_Editor::RescaleGeometry: the parts' bodies (a part placed twice is still one part), the placements' positions, the pairs' contact frames, the ranges and state values of sliding freedoms, a screw's pitch, a rack's pinion, a gear's radii and an exploded view's distances and pivots. Angles do not change. A factor that is not positive and finite raises `BuildError`.

```python
assembly.properties: _abc.MutableMapping[str, Any]  (property)
```
This assembly's own part properties — `part_number`, `name`, `revision`, or any key; text, numbers or dates — shared by every placement of it: written to STEP on its product, and the sub-assembly's row in a bill of materials. Set and removed in place.

```python
assembly.bom(mode: str = 'top', group_by: 'str | None' = None, columns: 'Sequence[str] | None' = None) -> dict[str, Any]
```
The bill of materials: `mode` `top` (this level, identical parts counted on one row), `indented` (every level, items numbered `1`, `1.1`, `2`, a sub-assembly's rows under it) or `parts` (every part, flattened, quantities multiplied through). Identical parts are those with the same body and properties, or with `group_by` the same value of that property. `columns` are the property keys listed (none: `part_number`, `name`, `description`, `material`). A part or sub-assembly whose `bom` is false is left out with everything under it. Each row has its `item`, `level`, `quantity`, `kind`, `properties`, and `unit_mass` and `total_mass` in kg — a declared `mass` property, or the volume times the density (a `density` property, else the `material`'s); none where neither is known, with a note saying so. An unknown mode or an empty column raises `BuildError`, starting `bom:`.

```python
assembly.bom_json(mode: str = 'top', group_by: 'str | None' = None, columns: 'Sequence[str] | None' = None) -> str
```
`Assembly.bom()` as JSON text: `mode`, `columns`, `rows` and `notes`.

```python
assembly.bom_csv(mode: str = 'top', group_by: 'str | None' = None, columns: 'Sequence[str] | None' = None) -> str
```
`Assembly.bom()` as CSV text: a header `item,quantity,<columns>,unit_mass,total_mass` and a line per row, quoted as RFC 4180 has it, lines ending CRLF.

```python
assembly.mass_properties(density: float = 1.0, densities: 'Mapping[str, float] | None' = None, accuracy: float = 0.0) -> AssemblyMass
```
What the whole assembly weighs and how it balances, at rest: every solid under it, at any depth, weighed by its density and placed where its placement frames put it, then summed by the parallel-axis theorem into one `AssemblyMass` — mass, volume, area, centroid, the inertia tensor about the centroid and about the assembly's origin, and the principal moments and axes, each figure with a first-order bound on its error built from the parts' own. A solid placed twice is measured once and counted twice.

`density` is every part's; `densities` overrides it by placement path (as `Assembly.parts()` names them), by a sub-assembly's path (every part under it), or by the solid's name — the most specific wins. A density of 0 leaves a part out, as a hidden or excluded body. `accuracy` is `Solid.mass()`'s.

A key that names no placement, sub-assembly or part, an assembly with no parts, one that weighs nothing, or a weighed part that is not a closed solid raises `BuildError`; the kernel's own words are prefixed `assembly_mass:`.

```python
assembly.parts() -> list[str]
```
The placement path of every solid under this assembly, at any depth: depth first, placements in order, the placement names down the tree joined by `/`, a `/` or `\` inside a name escaped with `\`, as `Assembly.pose()`'s keys are (`"a\/b/x"` for part `x` of a sub-assembly placed as `a/b`). The index `Assembly.swept_clash()`'s rows use. Empty for an assembly that places no solid.

```python
assembly.hole_series(point: 'Point3', direction: 'Point3', start_diameter: float, middle_diameter: float, end_diameter: float, *, head=None, head_diameter=0.0, head_depth=0.0, head_angle=math.radians(90), end_depth=None, tip_angle=math.radians(118), thread=None, thread_depth=None, left_handed=False, tolerance=None) -> AssemblySeriesResult
```
A hole series through this assembly's parts (SOLIDWORKS' hole series as an assembly feature), as an `AssemblySeriesResult`: the axis from `point` along `direction`, both where the parts are placed; the placed parts it enters, nearest first, drilled as `hole_series` drills bodies (the same arguments; `thread` taps the end, modelled). Each part is drilled in its own coordinates, once for every placement of it the axis enters, and put back in every placement of it in the whole tree — the hole is the part's. `hole_series`' refusals, a placement that is not rigid, and a cosmetic thread raises `BuildError`; the assembly is then unchanged.

```python
assembly.part_placements() -> list[tuple[float, ...]]
```
Where every solid under this assembly sits in the world, in `Assembly.parts()`' order: twelve numbers a part — origin, x axis, y axis, z axis, as every frame argument — its placement frames composed from the top down. Empty for an assembly that places no solid.

A list of 12-float tuples.

```python
assembly.posed_placements(values: Mapping[JointKey, float | Sequence[float]] | Iterable[tuple[JointKey, float | Sequence[float]]] | None = None, state: JointKey | None = None, ground: str | None = None) -> list[tuple[float, ...]]
```
Where every solid sits with the mechanism posed: what `Assembly.pose()` with the same arguments then `Assembly.part_placements()` give, number for number, without making the posed assembly — the call to make once per frame of an animation. `values`, `state` and `ground` as `Assembly.pose()` takes them; every refusal of `Assembly.pose()` raises `BuildError`, worded `posed_placements:`.

A list of 12-float tuples.

```python
assembly.pair_candidate(joint: str, candidate: 'JointCandidate', ranges: Iterable[Sequence[float | None] | None] | None = None) -> None
```
Give joint `joint` the pair a `JointCandidate` proposes: its kind at its frame, the parts where they stand — `Assembly.pair()` with the candidate's `kind` and `frame`, and `ranges` as that takes them. Every refusal of `Assembly.pair()` raises `BuildError`.

```python
assembly.explode_step(explode: str, components: 'Iterable[str] | str', kind: str = 'translate', direction: 'Sequence[float]' = (0.0, 0.0, 1.0), amount: float = 0.0, pivot: 'Sequence[float] | None' = None) -> int
```
Append a step to the exploded view `explode` (its first step makes it) and return the step's index — SOLIDWORKS' explode steps. `components` are placement paths as `Assembly.parts()` spells them, a part or a sub-assembly's path for every part under it. `kind` `translate` moves them `amount` along `direction`; `rotate` turns them `amount` radians about `direction` through `pivot`; `radial` moves each part `amount` straight away from the axis `direction` through `pivot`, from its reference point (the centre of its placed bounds) as the earlier steps left it — a part on the axis stays. A rotate's pivot is in assembled coordinates and rides the part's earlier moves, so a part's explode is its moves summed after its turns, in step order. An empty name, no components, a component naming no part, a zero direction, a rotate or radial step without a pivot, or a number not finite raises `BuildError`, and the assembly is left as it was.

```python
assembly.explode_step_count(explode: str) -> int
```
How many steps the exploded view `explode` has. An unknown explode raises `BuildError`.

```python
assembly.exploded_placements(explode: str, t: float) -> list[tuple[float, ...]]
```
Where every solid sits at `t` of the exploded view `explode`, as `Assembly.part_placements()` gives them (twelve numbers a part, in `Assembly.parts()`' order): step `k` (from 0) runs over `[k, k+1]`, linearly in distance and angle; 0 is assembled, the step count fully exploded. An unknown explode or a `t` outside `[0, steps]` raises `BuildError`.

```python
assembly.explode_trail(explode: str, part: int) -> list[tuple[float, float, float]]
```
Solid `part`'s explode line (its index in `Assembly.parts()`), the polyline an exploded view draws: its reference point from assembled to fully exploded, a point at each end of every step that moves it, a turn sampled every 5 degrees or finer; one point for a part no step moves. An unknown explode or a part past the last raises `BuildError`.

```python
assembly.explode_trails(explode: str) -> list[list[tuple[float, float, float]]]
```
`Assembly.explode_trail()` for every solid, in `Assembly.parts()`' order.

```python
assembly.explode_animation(explode: str, seconds_per_step: float = 1.0) -> Animation
```
The exploded view `explode` as an `Animation`: one target per part a step moves, named by its `Assembly.parts()` path; a linear translate track per moving step and a linear rotate track per turning step, step `k` over `[k, k+1]` times `seconds_per_step`. Played on a View with each target bound to its part, as a mechanism plays, it explodes; seeked back, it collapses. An unknown explode or a `seconds_per_step` not positive and finite raises `BuildError`.

```python
assembly.swept_clash(keyframes: Iterable[Mapping[JointKey, float | Sequence[float]] | Iterable[tuple[JointKey, float | Sequence[float]]]], clearance: float = 0.0, tolerance: 'float | None' = 0.05, resolution: float = 0.001, max_steps: int = 100000, allowed: Iterable[tuple[int, int]] = (), ground: str | None = None, joined: bool = False) -> list[SweptClash]
```
Every pair of this assembly's solids, indexed as `Assembly.parts()` lists them, that penetrates, touches or comes within `clearance` of the other anywhere while this assembly's own mechanism moves through `keyframes`, as `SweptClash` rows in pair order. Each keyframe maps joint keys to values as `Assembly.pose()`'s values do, and every keyframe names the same joints with the same number of values each (the first keyframe fixes their order); time runs in keyframe units, keyframe `k` at time `k`.

Between two keyframes each joint value moves linearly and each link is posed from those values, as `Assembly.pose()` poses it: a link swinging about a joint goes round its arc, not along its chord, and a coupled joint turns from its driver. Only this assembly's own joints move: a key into a sub-assembly is refused, and a sub-assembly rides the link its placement is in. `ground` names one of this assembly's links to hold fixed (default: its base, else its busiest link); solids in no link stay still too. Pairs on the two links a joint joins are not tested unless `joined`; `allowed` pairs of part indices are never tested. `tolerance` (0.05 by default) meshes the parts; the guarantee, `resolution` and `max_steps` are `Collider.swept_clash()`'s, and each row's `first` is the `Clash` at the posed frames, so its `Clash.solid()` rebuilds the contact.

Fewer than two keyframes, keyframes naming different joints or a different number of values for one, a joint given twice, a key into a sub-assembly, anything `Assembly.pose()` refuses of a key or its values, an unknown `ground`, a loop the motion leaves open, an `allowed` pair that is not two indices or one out of range, a part that is not a closed solid, or a bad tolerance, `clearance`, `resolution` or `max_steps` raises `BuildError`; the kernel's own words are prefixed `swept_clash:`.

```python
assembly.step_text(schema: Schema = None, unit: Unit = 'mm') -> str
```
This assembly, and everything placed under it, as one STEP file: this assembly the root product, each sub-assembly and each distinct part (the same solid with the same paint and name) written once, each placement an occurrence named as it was placed. `schema` and `unit` as `write_step`. An assembly reachable from this one, this one included, that places nothing raises `BuildError` — a reader would never show it.

```python
assembly.step(path: FilePath, schema: Schema = None, unit: Unit = 'mm') -> None
```
`Assembly.step_text()` written to a file.

```python
assembly.rhino3dm_bytes(unit: Unit = 'mm') -> bytes
```
This assembly, and everything placed under it, as one Rhino `.3dm`: each distinct part (as `Assembly.step_text()` counts them) a block holding its body, each sub-assembly a block of references to what it places — so nested assemblies are nested blocks — and this assembly's own placements references at the top of the file, on a layer named after it. Each reference is named as its placement was; block names are the parts' and assemblies' names made ones Rhino takes and numbered past any already taken, whatever their case. Bodies, colours and `unit` as `write_3dm`. An assembly reachable from this one, this one included, that places nothing raises `BuildError`.

```python
assembly.write_3dm(path: FilePath, unit: Unit = 'mm') -> None
```
`Assembly.rhino3dm_bytes()` written to a file by the library itself.

```python
assembly.to_scene(schema: Schema = None) -> cadaclysm.Scene
```
This assembly as a reader `Scene`, through STEP in memory; see `Solid.to_scene()`.

```python
assembly.close() -> None
```
Free this handle now. The garbage collector, or the language's scope, does it otherwise.

### History

```python
class History
```

What a verb did to its inputs' faces (or edges) — what `Solid.history()` and `Solid.edge_history()` return, read off the result's ids and origins alone. An input face is named `(operand, id)`: the operand its input's index in the verb's operand order (a boolean's target 0, its tool 1), the id its `Solid.face_id()`. Each list is in `(operand, id)` order, `generated` in id order.

```python
history.kept  (attribute)
```
The inputs that became exactly one output and kept their id, each as `(input, output id)`.

```python
history.modified  (attribute)
```
The inputs split (several outputs name them), merged (their output has other origins too) or renumbered (a cut's bore, a later operand's clashing id), each as `(input, [output ids])`; a split's first piece, which keeps the id, comes first.

```python
history.generated  (attribute)
```
The outputs with no origin: a fillet's round, the faces a split cuts.

```python
history.deleted  (attribute)
```
The inputs no output names, such as the caps of a cut's tool.

### Pmi

```python
class Pmi
```

One PMI item on a solid: a datum, a dimension, a geometric tolerance or a note, authored with `Solid.with_datum()` and its siblings or taken from a file by `Solid.from_node()`. From `Solid.pmi`; copied out when that is read, so it outlives the solid. The reader's `Pmi` fields, so one function reads either, but for the node.

```python
pmi.index  (attribute)
```
Its position in `Solid.pmi`.

```python
pmi.kind  (attribute)
```
`"datum"`, `"datum_target"`, `"dimension"`, `"tolerance"`, `"note"`, `"surface_finish"` or `"graphical"` (presentation tied to no semantic item).

```python
pmi.type  (attribute)
```
A tolerance's class (`"flatness"`, `"position"`, `"surface_profile"`, ...) or a dimension's (`"diameter"`, `"radius"`, `"linear_distance"`, `"angular_location"`, ...); empty where the kind has no subtype.

```python
pmi.name  (attribute)
```
The file's own name for it, empty where it gives none.

```python
pmi.label  (attribute)
```
A datum's letter (`"A"`) or a datum target's id (`"A1"`); empty otherwise.

```python
pmi.text  (attribute)
```
A note's text, or anything else the file says about the item in words; empty where it says nothing.

```python
pmi.callout  (attribute)
```
The item as a drawing writes it, with the standard symbols: a feature control frame (`⌖ ⌀0.2 Ⓜ | A | B | C`), a dimension's text (`⌀12.7 ±0.1`, `60° ±0.5°`), a datum's letter, a note's text.

```python
pmi.value  (attribute)
```
A dimension's nominal or a tolerance's zone, in document length units (radians for an angular dimension), or `None` where the file gives none.

```python
pmi.lower  (attribute)
```
A dimension's lower deviation from the nominal, signed (`-0.1`), or `None`.

```python
pmi.upper  (attribute)
```
A dimension's upper deviation from the nominal, signed (`+0.2`), or `None`.

```python
pmi.fit  (attribute)
```
A limits-and-fits class (`H7`, `g6`), empty where there is none.

```python
pmi.modifiers  (attribute)
```
Its modifiers: ISO 1101 / ASME Y14.5 letters for the material and zone modifiers (`M`, `L`, `F`, `P`, `T`, `U`, `ST`, `CZ`, ...) and words for the rest (`all_around`, `basic`, `diameter_zone` for a zone written with ⌀, ...).

```python
pmi.datums  (attribute)
```
A tolerance's datum reference frame in compartment order: (label, modifiers) pairs, the label a letter (`A`) or a common datum (`A-B`). Empty for every other kind.

```python
pmi.targets  (attribute)
```
What it annotates now: (element, index, side) — `"face"`, `"edge"` or `"body"`; the face's index on the solid, the edge's index in `Solid.edge_rows`, or 0 for the body; and 0, or 1 for the second side of a location dimension.

```python
pmi.polylines  (attribute)
```
Always empty: a solid's PMI is semantic, and the drawn presentation stays the file's.

```python
pmi.unit_size  (attribute)
```
A per-unit tolerance's unit, in document length units: the length its zone holds over (per unit length), or, per unit area, a square's side, a rectangle's first side, a circle's diameter. `None` for a zone over the whole feature. The callout writes it after the zone (`⏥ 0.05/25×25`).

```python
pmi.unit_second_size  (attribute)
```
A rectangular unit area's second side, or `None`.

```python
pmi.unit_area  (attribute)
```
A per-unit tolerance's unit area: `"square"`, `"rectangular"` or `"circular"`; empty for a unit length or no unit.

### PmiView

```python
class PmiView
```

One saved view on a solid: a named camera, its section planes and the PMI items it shows, authored with `Solid.with_pmi_view()` or taken from a file by `Solid.from_node()`. From `Solid.pmi_views`; copied out when that is read, so it outlives the solid. The reader's `PmiView` fields, in the solid's own frame and units.

```python
pmiView.index  (attribute)
```
Its position in `Solid.pmi_views`.

```python
pmiView.name  (attribute)
```
The view's name (`"MBD_A"`, `"Front"`), empty where the file gives none.

```python
pmiView.eye  (attribute)
```
Where the camera stands, (x, y, z) in the document's coordinates.

```python
pmiView.direction  (attribute)
```
The unit vector the camera looks along.

```python
pmiView.up  (attribute)
```
The unit vector up on the screen, at right angles to `direction`.

```python
pmiView.perspective  (attribute)
```
True for a perspective (central) projection, false for a parallel one.

```python
pmiView.view_plane_distance  (attribute)
```
From the eye to the view plane, along `direction`.

```python
pmiView.window_width  (attribute)
```
The view window's width on the view plane.

```python
pmiView.window_height  (attribute)
```
The view window's height on the view plane.

```python
pmiView.front_clip  (attribute)
```
The near clipping plane's distance from the eye, or `None` where the view does not clip there.

```python
pmiView.back_clip  (attribute)
```
The far clipping plane's distance from the eye, or `None` where the view does not clip there.

```python
pmiView.clip_planes  (attribute)
```
The view's section planes, each a point on the plane and its unit normal in the document's coordinates: the model is shown only behind every one, on the side each normal points away from (a STEP AP242 `CAMERA_MODEL_D3_MULTI_CLIPPING`). Empty for a view that does not cut.

```python
pmiView.items  (attribute)
```
The items the view shows, as positions in `Solid.pmi`, ascending.

### Edge

```python
class Edge
```

One edge of a solid as plain data, copied out of it: what `Solid.edge_rows` lists and `Solid.fillet()` takes.

A method that takes edges — `Solid.fillet()`, `Solid.chamfer()`, `Solid.edges_coloured()` — takes a list of them, `Edge` values or their indices, and refuses a single one: one edge is a list of one. So do the face and corner lists of `Solid.drop_faces()`, `Solid.shell()` and `Profile.round()`; `Solid.push_pull()` takes one face on its own or a list.

```python
edge.index  (attribute)
```
Its index — what `Solid.fillet()` and `Solid.chamfer()` take.

```python
edge.kind  (attribute)
```
The curve: `line`, `circle`, `ellipse`, `parabola`, `hyperbola`, `nurbs` or `other`.

```python
edge.faces  (attribute)
```
The faces meeting on it, as face indices.

```python
edge.segments  (attribute)
```
The two ends of each piece of the edge.

```python
edge.curve  (attribute)
```
The edge's exact curve, as a `Curve` — `None` for an edge with no exact curve (kind `other`). Filled when the edges are listed, so the edge stays plain data.

```python
edge.is_line: bool  (property)
```
Whether the edge is straight.

```python
edge.direction: tuple[float, float, float] | None  (property)
```
The unit direction of a straight edge, or `None` for a curved one. Picking the vertical edges of a plate is a filter on this.

### Curve

```python
class Curve
```

One edge's, or one intersection chain's, exact curve as plain data, copied out: what `Edge.curve` or `Chain.curve` holds. `kind` is `line`, `circle`, `ellipse`, `parabola`, `hyperbola` or `nurbs`.

`t0..t1` is the edge's (or the chain's) parameter range on its own curve: a line's fraction (0..1 over `origin -> origin + x`, where `x` is the full `to - from`, NOT unit — so `point(t) = origin + x*t`); a circle's or ellipse's angle in radians about `origin` in the `x, y` plane (`point(t) = origin + x*radius*cos(t) + y*radius2*sin(t)`, `radius2 = radius` for a circle); a parabola's own parameter with `radius` its focal length `F` (`point(t) = origin + x*F*t*t + y*2*F*t`, `radius2` 0); a hyperbola's with `radius, radius2` its semi-axes `a, b` (`point(t) = origin + x*a*cosh(t) + y*b*sinh(t)`); a NURBS's knot parameter (`knots[degree] <= t0 < t1 <= knots[n]`). Frame vectors `x, y, z` are unit for conics; for a line `x` is the direction with length = the line's length and `y, z` are zero. Always `t0 < t1`: an edge whose segments run against its curve's own parameter reports the same range — read the direction from `Edge.segments`, not from the range. A chain's `Chain.points` always run WITH the curve's own parameter instead: `point(t0)` is the chain's first point and `point(t1)` its last for an open chain (a closed chain simply goes once round, `t0..t1` its whole domain).

For a NURBS the frame is zero and so are the radii; for a conic or a line `degree` is 0 and `knots`, `poles` are empty. Evaluating `point(t)` is left to the caller for now.

```python
curve.kind  (attribute)
```
The curve: `line`, `circle`, `ellipse`, `parabola`, `hyperbola` or `nurbs`. Never `other`: a curve of that kind is `None` instead.

```python
curve.origin  (attribute)
```
The frame's origin, three numbers: a circle's or ellipse's centre, a parabola's vertex, a hyperbola's centre, a line's start. Zero for a NURBS.

```python
curve.x  (attribute)
```
The frame's first axis: a conic's unit direction at angle 0 (a parabola's or hyperbola's axis); for a line the whole `to - from`, so `origin + x` is its far end. Zero for a NURBS.

```python
curve.y  (attribute)
```
The frame's second axis: a conic's unit direction at a quarter turn. Zero for a line or a NURBS.

```python
curve.z  (attribute)
```
The frame's normal, `x` cross `y`, unit for a conic. Zero for a line or a NURBS.

```python
curve.radius  (attribute)
```
A circle's radius, an ellipse's along `x`, a parabola's focal length, a hyperbola's semi-axis along `x`; 0 for a line or a NURBS.

```python
curve.radius2  (attribute)
```
An ellipse's radius along `y`, a hyperbola's semi-axis along `y`; equal to `radius` for a circle; 0 for a parabola, a line or a NURBS.

```python
curve.t0  (attribute)
```
Where the edge starts on the curve, in the range convention above.

```python
curve.t1  (attribute)
```
Where it ends: greater than `t0`. A whole circle is one edge, `t1 - t0` a full turn. On a conic `t1` may exceed 2pi when the arc crosses angle 0 (say `t0` 5.6, `t1` 7.0): keep the angles as reported and never normalise them into `0..2pi`, or the arc is drawn the long way round.

```python
curve.degree  (attribute)
```
A NURBS's degree; 0 for a conic or a line.

```python
curve.knots  (attribute)
```
A NURBS's knot vector, `poles + degree + 1` long; empty for a conic or a line.

```python
curve.poles  (attribute)
```
A NURBS's control points, three numbers each; empty for a conic or a line.

```python
curve.value: Line | Circle | Arc | Ellipse | None  (property)
```
This curve as a value: a line a `Line` from `origin` to `origin + x`; a circle a `Circle` over a full turn, else the `Arc` over `t0..t1`; an ellipse its whole `Ellipse` (the range stays here: there is no elliptical-arc value); any other kind `None`.

```python
curve.weights  (attribute)
```
One weight per pole for a rational NURBS; `None` for a plain (non-rational) B-spline, a conic or a line.

### Cancel

```python
class Cancel
```

A cancel token. Hand it to a long kernel call and trigger it from anywhere — another thread, a timer, the call's own `progress` callback — and the call stops at its next checkpoint, within about 50 ms, and fails as cancelled (`Cancelled`): never a half-built result, its inputs and the kernel's caches as they were. Booleans, split, intersect, fillet, shell, thicken, meshing, mass properties, closest points, `Solid.check()`, FEM meshing and document evaluation can be cancelled; a cancelled evaluation keeps the nodes it had already rebuilt and names the one it stopped in.

A token made with a `timeout` (seconds above 0) triggers itself once that long has passed. Once triggered it stays triggered: one token can stop several calls, in turn or at once on several threads, and every later call handed it fails at once — so make a new one per call. `cancellable.json`, beside the C library, lists for every entry point that hears progress whether it can be cancelled and how fast.

```python
cancel.trigger() -> None
```
Stops every call this token is armed on at its next checkpoint, and every later call handed it. Lasting and idempotent; safe from any thread.

```python
cancel.triggered: bool  (property)
```
Whether `Cancel.trigger()` was called or the `timeout` has passed.

```python
cancel.close() -> None
```
Frees the token; safe while a call on another thread still holds it. Calling it again does nothing, and a closed token's `Cancel.trigger()` does nothing.

```python
```
How a call its token stopped fails: the library's own refusal, whose message starts with `cancelled` (`cancelled: <where>`, as a document evaluation's `cancelled: evaluating node "<id>"`). Nothing half-built comes back, and the call's inputs are as they were before it.

A `BuildError`, so what catches those catches this too.

```python
submit(fn: 'Callable[..., Any]', *args) -> concurrent.futures.Future
```
A call run on the kernel's own thread pool, with a token of its own armed, as a future whose cancel stops the call even while it runs: every kernel call it makes is cancellable, those taking no token of their own included. The future ends cancelled only once the call has returned on its thread, so nothing is still running when waiting on it ends.

`submit(fn, *args, **kw)`: a `concurrent.futures.Future`, whose `cancel()` on a running call triggers its token and returns `True`; `result()` then raises `concurrent.futures.CancelledError`. Under Pyodide the call runs here, before `submit` returns.

```python
solid.submit(method: 'str | Callable[..., Any]', *args) -> concurrent.futures.Future
```
A method run on this solid in the background, as `Cancel.submit` runs a call: a method's name (`solid.submit("join", pin, tolerance=0.01)`) or a function called with the solid first. The future's cancel stops the call even while it runs.

### Diagnostics

```python
class Diagnostics
```

Structured diagnostics — `Solid.check_diagnostics()`, `Document.diagnostics()`: a sequence of `Diagnostic`, in their source's order, each with a level, a stable code to match on, a message for people, and the faces, edges and document nodes it is about. The text diagnostics are unchanged beside them.

```python
diagnostics.entries  (attribute)
```
The `Diagnostic` entries, in order.

```python
diagnostics.json  (attribute)
```
The library's own JSON text, `[{"level", "code", "message", "faces", "edges", "nodes"}]`: the same entries, for a host that keeps or sends them on.

### Diagnostic

```python
class Diagnostic
```

One entry of `Diagnostics`, as plain data.

```python
diagnostic.level  (attribute)
```
`"info"`, `"warning"` or `"error"`.

```python
diagnostic.code  (attribute)
```
A stable short snake_case name to match on, as `open` or `node_error`.

```python
diagnostic.message  (attribute)
```
What happened, for people.

```python
diagnostic.faces  (attribute)
```
The face ids it is about; empty for none.

```python
diagnostic.edges  (attribute)
```
The edge ids it is about; empty for none.

```python
diagnostic.nodes  (attribute)
```
The document node ids it is about; empty for none.

### AssemblyMass

```python
class AssemblyMass
```

An assembly's mass properties at rest: what `Assembly.mass_properties()` returns. Every figure carries a first-order bound on its error, built from its parts' own `Mass` errors.

```python
assemblyMass.mass  (attribute)
```
The total mass: each part's density times its volume, summed.

```python
assemblyMass.mass_error  (attribute)
```
The bound on `AssemblyMass.mass`'s error.

```python
assemblyMass.volume  (attribute)
```
The volume of every weighed part, summed (a part placed twice counts twice).

```python
assemblyMass.volume_error  (attribute)
```
The bound on `AssemblyMass.volume`'s error.

```python
assemblyMass.area  (attribute)
```
The surface area of every weighed part, summed.

```python
assemblyMass.area_error  (attribute)
```
The bound on `AssemblyMass.area`'s error.

```python
assemblyMass.centroid  (attribute)
```
The centre of mass, in the assembly's own frame.

```python
assemblyMass.centroid_error  (attribute)
```
The bound on `AssemblyMass.centroid`'s error, a distance.

```python
assemblyMass.inertia  (attribute)
```
The inertia tensor about the centre of mass, three rows, products of inertia negated as `Mass.inertia`'s.

```python
assemblyMass.inertia_error  (attribute)
```
The bound on every entry of `AssemblyMass.inertia`.

```python
assemblyMass.inertia_origin  (attribute)
```
The inertia tensor about the assembly's origin: `AssemblyMass.inertia` moved by the parallel-axis theorem.

```python
assemblyMass.inertia_origin_error  (attribute)
```
The bound on every entry of `AssemblyMass.inertia_origin`.

```python
assemblyMass.principal_moments  (attribute)
```
The eigenvalues of `AssemblyMass.inertia`, ascending.

```python
assemblyMass.principal_axes  (attribute)
```
The unit axes the principal moments belong to, row `i` for moment `i`.

```python
assemblyMass.accuracy_met  (attribute)
```
Every part's measurement met the accuracy asked for.

```python
assemblyMass.from_mesh  (attribute)
```
Some part was measured on a mesh rather than on exact surfaces.

```python
assemblyMass.parts  (attribute)
```
Every placement weighed, as `AssemblyMassPart` rows in `Assembly.parts()`' order; a part given density 0 is not among them.

### AssemblyMassPart

```python
class AssemblyMassPart(NamedTuple)
```

One placement `Assembly.mass_properties()` weighed, as a named tuple: its placement `path` (as `Assembly.parts()` names it), its solid's `name` (`None` for an unnamed one), the `density` it was weighed with, its `mass` and `volume`, and its `centroid` where it is placed, in the assembly's frame.

### Mass

```python
class Mass
```

What a body measures, per unit density: what `Solid.mass()` returns. Every figure carries a bound on its own error, because a measurement without one cannot be compared with anybody else's — including another kernel's. Measured on the exact surfaces where a face has one and on a mesh where it has not, which `Mass.from_mesh` reports.

```python
mass.closed  (attribute)
```
The body is topologically closed. Only then do the volume, the centroid and the inertia mean anything; they are not numbers at all otherwise.

```python
mass.inverted  (attribute)
```
Every face pointed inward. The figures are given as if they had not.

```python
mass.accuracy_met  (attribute)
```
Every error came under the accuracy asked for. `false` where the refinement gave up first — the values and their errors are still honest, simply less certain.

```python
mass.from_mesh  (attribute)
```
Measured on a mesh rather than on exact surfaces: exact for that mesh, and its errors are then the rounding floor rather than a statement about the surface.

```python
Mass.of(solid: 'Solid', accuracy: float = 0.0) -> Mass
```
Measure `solid` at `accuracy`, which is the same call as `Solid.mass()` written the other way round: `Mass.of(solid)` where the body reads better as the object of the sentence.

```python
mass.mass(density: float) -> float
```
`density * volume`, in whatever units the model and the density agree on. Per unit density is what everything here is, because an assembly of two materials would have to undo a density applied on its behalf — so `Mass.of(part).mass(7850)` is a steel part in kilograms where the model is in metres, and the inertia scales the same way.

```python
mass.area  (attribute)
```
The surface area.

```python
mass.area_error  (attribute)
```
A bound on `area`'s own error.

```python
mass.volume  (attribute)
```
The volume enclosed, where `Mass.closed`.

```python
mass.volume_error  (attribute)
```
A bound on `volume`'s own error.

```python
mass.centroid  (attribute)
```
The volume's centroid, where `Mass.closed`.

```python
mass.centroid_error  (attribute)
```
A bound on the distance from `centroid` to the true centroid.

```python
mass.inertia  (attribute)
```
The inertia tensor about the centroid, row-major and symmetric, products of inertia negated (`inertia[0][1]` is minus the integral of `(x - gx)(y - gy)`).

```python
mass.inertia_error  (attribute)
```
A bound on every entry of `inertia`.

```python
mass.principal_moments  (attribute)
```
The tensor's eigenvalues, ascending.

```python
mass.principal_axes  (attribute)
```
Their axes, one unit vector each, in the same order.

### OrientedBox

```python
class OrientedBox
```

What `Solid.oriented_box()` returns: a closed solid's box on its principal axes. Not the minimal box in general, and with equal moments the axes are a free choice; see `Solid.oriented_box()`.

```python
orientedBox.centre  (attribute)
```
The box's middle, not the body's centroid.

```python
orientedBox.axes  (attribute)
```
The three unit axes, one row each: orthonormal and right-handed.

```python
orientedBox.half  (attribute)
```
The half-extent along each axis: the body's exact extent, grown by a billionth of the box's diagonal.

### Length

```python
class Length
```

A measured length — what `Solid.edge_length()` and `Profile.length()` return — beside an estimate of its error. The error is an estimate of the distance from the true length, not a proof.

```python
length.length  (attribute)
```
The length.

```python
length.error  (attribute)
```
An estimate of how far `length` is from the true length.

```python
length.accuracy_met  (attribute)
```
The error came under the accuracy asked for. `false` where the refinement stopped at its depth limit first: the figure is then less certain than was asked, and `error` says by how much.

```python
length.from_polyline  (attribute)
```
The curve was a sampled polyline: exact for its points and not for whatever they were sampled from.

### FaceArea

```python
class FaceArea
```

One face's exact area — what `Solid.face_area()` returns — beside an estimate of its error, measured as `Solid.mass()` measures a body's area, so a body's face areas add up to its area. The error is an estimate, not a proof.

```python
faceArea.area  (attribute)
```
The area.

```python
faceArea.area_error  (attribute)
```
An estimate of how far `area` is from the true area.

```python
faceArea.accuracy_met  (attribute)
```
The error came under the accuracy asked for. `false` where the refinement stopped first: the figure is then less certain than was asked, and `area_error` says by how much.

```python
faceArea.from_mesh  (attribute)
```
The face had no exact surface form and its mesh was measured: exact for the mesh, not for whatever it was meshed from.

### AreaMass

```python
class AreaMass
```

A set of faces' mass properties as a thin shell of unit areal density — what `Solid.faces_mass()` returns — each figure beside a bound on its own error. The first moment about the origin is `area` times `centroid`; the second moments about the centroid are half the trace of `inertia` on the diagonal less `inertia`, the products' signs restored. Where two principal moments agree within `inertia_error`, any orthonormal pair spanning their plane is as right as another.

```python
areaMass.area  (attribute)
```
The area.

```python
areaMass.area_error  (attribute)
```
A bound on `area`'s own error.

```python
areaMass.centroid  (attribute)
```
The centroid of the faces' area.

```python
areaMass.centroid_error  (attribute)
```
A bound on the distance from `centroid` to the true centroid.

```python
areaMass.inertia  (attribute)
```
The inertia tensor about the centroid, three rows of three, symmetric, products of inertia negated.

```python
areaMass.inertia_error  (attribute)
```
A bound on every entry of `inertia`'s error.

```python
areaMass.principal_moments  (attribute)
```
The tensor's eigenvalues, ascending.

```python
areaMass.principal_axes  (attribute)
```
Their axes, unit and right-handed, row `i` the axis of moment `i`.

```python
areaMass.radii  (attribute)
```
The radius of gyration about each principal axis, `sqrt(principal_moments[i] / area)`.

```python
areaMass.accuracy_met  (attribute)
```
Every error is within the accuracy asked of its scale (the area; the faces' diagonal for the centroid; the area times the diagonal squared for the inertia).

### LengthMass

```python
class LengthMass
```

A curve's length mass properties per unit length density — what `NurbsCurve.mass()` returns, as Rhino's LengthMassProperties — each figure beside an estimate of its own error. Where two principal moments agree within `inertia_error`, any orthonormal pair spanning their plane is as right as another.

```python
lengthMass.length  (attribute)
```
The length.

```python
lengthMass.length_error  (attribute)
```
An estimate of `length`'s own error.

```python
lengthMass.centroid  (attribute)
```
The centroid of the curve's length.

```python
lengthMass.centroid_error  (attribute)
```
An estimate of the distance from `centroid` to the true centroid.

```python
lengthMass.inertia  (attribute)
```
The inertia tensor about the centroid, three rows of three, symmetric, products of inertia negated.

```python
lengthMass.inertia_error  (attribute)
```
An estimate of every entry of `inertia`'s error.

```python
lengthMass.principal_moments  (attribute)
```
The tensor's eigenvalues, ascending.

```python
lengthMass.principal_axes  (attribute)
```
Their axes, unit and right-handed, row `i` the axis of moment `i`.

```python
lengthMass.radii  (attribute)
```
The radius of gyration about each principal axis, `sqrt(principal_moments[i] / length)`.

```python
lengthMass.accuracy_met  (attribute)
```
Every error is within the accuracy asked of its scale.

```python
lengthMass.from_polyline  (attribute)
```
The curve was a sampled polyline: exact for its points and not for whatever they were sampled from.

### SectionCurve

```python
class SectionCurve
```

One curve of `Solid.section_curves()` or `Solid.contour_curves()`.

```python
sectionCurve.curve  (attribute)
```
The curve, a `NurbsCurve`; its `NurbsCurve.fit_error` is `error`.

```python
sectionCurve.plane  (attribute)
```
The contour plane it lies in, by index; 0 for a single section.

```python
sectionCurve.closed  (attribute)
```
It comes back to its start.

```python
sectionCurve.exact  (attribute)
```
Every piece of it was an exact curve: a line, circle, ellipse or NURBS crossing, or a face's own edge.

```python
sectionCurve.error  (attribute)
```
Its fit error; 0 where exact.

### Isocline

```python
class Isocline
```

One curve of `Solid.isoclines()`.

```python
isocline.curve  (attribute)
```
The curve, a `NurbsCurve`; its `NurbsCurve.fit_error` is `error`.

```python
isocline.face  (attribute)
```
The face it lies on, by index.

```python
isocline.closed  (attribute)
```
It comes back to its start.

```python
isocline.exact  (attribute)
```
It is the surface's exact answer: a circle or line on a sphere, cylinder or cone.

```python
isocline.error  (attribute)
```
Its fit error; 0 where exact.

### ProjectedCurve

```python
class ProjectedCurve
```

One curve of `CompositeCurve.projected()`: a stretch of the wire's image lying on one face.

```python
projectedCurve.curve  (attribute)
```
The curve, a `NurbsCurve`; its `NurbsCurve.fit_error` is `error`.

```python
projectedCurve.face  (attribute)
```
The face it lies on.

```python
projectedCurve.closed  (attribute)
```
It comes back to its start.

```python
projectedCurve.exact  (attribute)
```
It is the wire's exact image: onto a plane every way of projecting is exact, the image carried through the curve's control points.

```python
projectedCurve.error  (attribute)
```
How far it stands off the exact image (the largest distance found); 0 where exact.

### CompositeFoot

```python
class CompositeFoot(NamedTuple)
```

The nearest point of a `CompositeCurve` to a point, from `CompositeCurve.closest_point()`, as a named tuple: the chain's parameter `t` there, the `point`, its `distance` from the point asked about, and the `piece` it lies on (the earlier one on a tie).

### CompositeCurve

```python
class CompositeCurve
```

A chain of curves walked as one curve, as OpenCascade's BRepAdaptor_CompCurve and Fusion's Path. `CompositeCurve(curves, tolerance=None)` lays `NurbsCurve`s end to end in whatever order and direction makes their ends meet within `tolerance` (none: their effective tolerance): the first keeps its direction, each other is attached at the end of the chain it meets — the nearest where several do — and reversed where it runs the other way; the curves are copied and kept exact. **One parameter**: piece `i` occupies `[start_i, start_i + its own span]`, the first starting at 0 — the pieces' own spans laid end to end — and at a joint the piece starting there answers. No curves, an invalid one, or one meeting neither end of the chain (named, with its gap) raises `BuildError`. Immutable; close it when done, or let the language's scope do it; see Lifetimes.

```python
CompositeCurve.from_edges(solid: 'Solid', edges: 'Iterable[int]', tolerance: 'float | None' = None) -> CompositeCurve
```
Edges `edges` of `solid` laid end to end into one chain, as the constructor lays curves: each edge's exact curve over its range (Fusion's Path.create over edges). An edge past the end or with no exact curve, or a gap past `tolerance` (none: the solid's effective tolerance), raises `BuildError`.

```python
compositeCurve.pieces: list[NurbsCurve]  (property)
```
The pieces in chain order, each a `NurbsCurve` running the way the chain does.

```python
compositeCurve.piece_range(i: int) -> tuple[float, float]
```
The range piece `i` occupies in the chain's parameter. A piece past the end raises `BuildError`.

```python
compositeCurve.domain: tuple[float, float]  (property)
```
The chain's parameter range, `(0, total)`, the pieces' spans summed.

```python
compositeCurve.is_closed: bool  (property)
```
The chain's end comes back to its start within the tolerance it was made at.

```python
compositeCurve.point(t: float) -> tuple[float, float, float]
```
The point at the chain's parameter `t`, clamped to the domain.

```python
compositeCurve.derivatives(t: float, order: int = 2) -> list[tuple[float, float, float]]
```
The point and its derivatives at `t` up to `order` (at most 8), `[C, C', C'', ...]`, with respect to the chain's parameter — the piece's own, a piece only being shifted along it.

```python
compositeCurve.length(accuracy: float = 0.0) -> Length
```
The chain's `Length`: every piece's at the relative `accuracy` (0: the default), summed, the error estimates summed and `accuracy_met` where every piece met it.

```python
compositeCurve.closest_point(p: Point3) -> CompositeFoot
```
The nearest point of the chain to `p`, a `CompositeFoot`. A point not finite raises `BuildError`.

```python
compositeCurve.to_nurbs() -> NurbsCurve
```
The chain joined into one `NurbsCurve` (as `NurbsCurve.join()`): C0 at the joints, every piece raised to the highest degree among them, exact; its parameter is the join's, each piece over `[k, k + 1]`.

```python
compositeCurve.projected(solid: 'Solid', faces: 'Iterable[int] | None' = None, along: 'Point3 | None' = None, eye: 'Point3 | None' = None, max_distance: 'float | None' = None, tolerance: 'float | None' = None) -> list[ProjectedCurve]
```
The chain projected onto `faces` of `solid` (none: every face), as OpenCascade's BRepAlgo_NormalProjection and BRepProj_Projection: along the direction `along`, both ways (cylindrical); from the eye at `eye`, along the rays through the chain beyond the eye (conical); or, with neither, along the faces' normals — each point to its nearest point on a face's surface, within `max_distance` (none: no limit). A face receives the stretches whose image lies inside its trims, cut at its edges, and a ray crossing a face twice gives both. A list of `ProjectedCurve`, in chain order: exact onto a plane in every mode, fitted within `tolerance` (none: the solid's effective tolerance) elsewhere. A chain missing every face gives an empty list; a face past the end, a zero direction, or both `along` and `eye` raises `BuildError`.

### NurbsCurve

```python
class NurbsCurve
```

A curve in space to model with — always a NURBS, so a line, an arc or a conic is an exact rational one. `NurbsCurve(points, degree=3, weights=None, knots=None)` builds one from its control points (degree 1 to 7; weights positive, one per point; the full knot vector, non-decreasing, or None for clamped and uniform); `NurbsCurve.through()`, `NurbsCurve.fit()`, `NurbsCurve.from_edge()`, `NurbsCurve.isocurve()` and `NurbsCurve.blend()` build the rest. Immutable: every edit returns a new curve. Not `Curve`, the plain data an edge's curve is copied out as.

**A face is its whole surface here**: projecting onto, pulling to and crossing a face ignore its trims, so a curve projected past a face's edge lands on the surface's continuation. A curve projected or pulled onto a face is a 3D curve fitted through points on the surface, within the tolerance asked (`NurbsCurve.fit_error` says how close it came), not a curve in the face's parameters. Every refusal names the C call, e.g. `nurbs_curve_trimmed: ...`.

```python
NurbsCurve.through(points: 'Iterable[Point3]', degree: int = 3, closed: bool = False, start_tangent: 'Point3 | None' = None, end_tangent: 'Point3 | None' = None) -> NurbsCurve
```
The curve of `degree` through `points` in order, chord-length parametrised. `closed=True` closes it back to the first point, smooth across the seam (`C^(degree-1)`); an open curve may leave along `start_tangent` and arrive along `end_tangent` (directions; their length does not matter). Too few points for the degree, a point repeating the one before it, or a closed curve given end tangents, raises `BuildError`.

```python
NurbsCurve.hermite(points: 'Iterable[Point3]', tangents: 'Iterable[Point3]') -> NurbsCurve
```
The cubic Hermite spline through `points` with first derivatives `tangents` there, one per point: the parameter runs 0, 1, 2, ... from point to point, each span the cubic Bezier `P_i, P_i + T_i / 3, P_(i+1) - T_(i+1) / 3, P_(i+1)`. Fewer than two points, a different number of tangents or a coordinate that is not finite raises `BuildError`.

```python
NurbsCurve.fit(points: 'Iterable[Point3]', degree: int = 3, tolerance: 'float | None' = 0.001) -> NurbsCurve
```
A curve of `degree` within `tolerance` of every point, through the first and the last (least squares, growing its control points until the tolerance is met); its `NurbsCurve.fit_error` is the largest distance from a point to it. A tolerance not positive raises `BuildError`.

```python
NurbsCurve.from_equation(x: str, y: str = '0', z: str = '0', t: 'tuple[float, float]' = (0.0, 1.0), params: 'dict[str, float] | None' = None, tolerance: 'float | None' = 0.0001, degree: int = 3, closed: 'bool | None' = None, max_points: 'int | None' = None, frame=None, var: str = 't') -> NurbsCurve
```
The curve of the formulas `x`, `y`, `z` (`y` and `z` `"0"` by default) over `t` = (`t0`, `t1`), as SOLIDWORKS' equation-driven curve and NX's law curve by equation: sampled adaptively, fitted in the formulas' own parameter — its domain is `t`, and its point at `t` lies within `NurbsCurve.fit_error` of the formulas' point there — and checked against the formulas between the samples too; `NurbsCurve.samples` is how many samples it took. `x` `"t"` gives the explicit `y = f(x)` form.

The formulas are text in the document's expression language — its functions (`sqrt`, `abs`, `sin`, `atan2`, `exp`, `ln`, `log`, `min`, `if`, `deg`, ...), units and dimension checks — so they cross every binding unchanged. **Angles are radians**: `sin`, `cos` and `tan` read a plain number as radians, so `cos(2 * pi * t)` over `t` from 0 to 1 is one turn; write `cos(deg(t))` to read `t` as degrees (`t` from 0 to 360 one turn); `pi` is the plain number 3.14159.... Each coordinate must come out a length or a plain number (a length with a unit converts to millimetres). `params` names the other numbers the formulas read; `var` renames the sampling variable (`t` by default).

`tolerance` 1e-4 by default; `degree` 1 to 7 (3); `closed` `None` closes the curve where its ends meet within the tolerance — periodic where the seam is smooth, a corner kept where it is not — `False` never, `True` always; `max_points` (5000) caps the samples; `frame` is where the formulas' coordinates are read. A formula that does not parse or reads an unknown name, one that fails or is not finite at some `t` (named: `y at t = 0.5: sqrt of a negative number`), a coordinate that is not a length, or a tolerance not reached within `max_points` raises `BuildError`.

The default fit targets position, not its derivatives: on a helix (cos t, sin t, 0.2 t over two turns) it lies 6e-5 off but its curvature is 2.3% off and its torsion 4%. For curvature or torsion work ask for `degree` 5 and `tolerance` 1e-6: 0.02% and 0.14% off, 37 control points against 31 and about twice the time.

```python
NurbsCurve.fair(points: 'Iterable[Point3]', degree: int = 5, tolerance: 'float | None' = 0.001, no_inflection: 'bool | tuple[float | None, float | None] | None' = None) -> NurbsCurve
```
The smoothest curve of `degree` (3 to 7) within `tolerance` of every point, through the first and the last: least squares plus the curvature's derivative squared, weighed as heavily as the tolerance allows. Where `NurbsCurve.fit()` follows the points' noise, this spends the tolerance on a calm curvature comb (`NurbsCurve.comb()`) — a design line traced off a drawing comes back fair. `no_inflection=True` keeps the curvature from turning over anywhere; a pair of point indices `(i, j)` (fractions between points, None an open end) only between those points. Its `NurbsCurve.fit_error` is the largest distance from a point to it. A degree outside 3 to 7, or a hold no curve within the tolerance can keep, raises `BuildError`.

```python
nurbsCurve.faired(degree: int = 5, tolerance: 'float | None' = 0.001, no_inflection: 'bool | tuple[float | None, float | None] | None' = None) -> NurbsCurve
```
This curve faired: the smoothest curve of `degree` within `tolerance` of it, from its start to its end, as `NurbsCurve.fair()` makes one from points; the `no_inflection` pair is this curve's own parameters here. Its `NurbsCurve.fit_error` is the largest distance found between the two.

```python
NurbsCurve.from_edge(solid: 'Solid', edge: 'Edge | int') -> NurbsCurve
```
Edge `edge` of `solid` (an `Edge` or its index) as an exact NURBS over the edge's own span of its curve, running the way the edge runs. An edge with no exact curve raises `BuildError`.

```python
NurbsCurve.isocurve(solid: 'Solid', face: int, along_u: bool, at: float) -> NurbsCurve
```
The isocurve of face `face` of `solid`'s surface: along `u` at `v = at` when `along_u`, else along `v` at `u = at`. NURBS faces only: a plane or a quadric face raises `BuildError`, as does an `at` outside the surface's domain.

```python
NurbsCurve.from_two_views(a: 'NurbsCurve', direction_a: 'Point3', b: 'NurbsCurve', direction_b: 'Point3', tolerance: 'float | None' = 0.0) -> list[SectionCurve]
```
The space curve whose projection along `direction_a` is `a` and along `direction_b` is `b` — a curve drawn in two sketches, each direction its sketch's normal, made one: where the sheets the two curves sweep along their directions cross. Each result is a cubic within `tolerance` (0 or `None`: both curves' own) of the exact crossing (`exact` false, `error` how far), running as `a` runs; stretches meeting end to end are one curve, `closed` where it comes back to its start. Pieces of either curve flat along `direction_a × direction_b` are left out, and two views with no overlap give an empty list. A direction zero, or the two parallel, raises `BuildError`.

```python
NurbsCurve.face_isocurves(solid: 'Solid', face: int, along_u: bool, at: float, tolerance: 'float | None' = 0.0) -> list[NurbsCurve]
```
The pieces of face `face`'s isocurve of `solid` that lie inside its trims, as Rhino's TrimAwareIsoCurve, in order along it: along `u` at `v = at` when `along_u`, else along `v` at `u = at`. Exact on every surface kind (a sampled profile's falls back to a fit at `tolerance`, 0 or `None` the solid's own); each piece's ends are polished onto the edges they meet, and its `NurbsCurve.fit_error` is the larger of its fit error and those ends' distance from their edges. A periodic seam is crossed in one piece; an `at` the face never reaches gives an empty list. `Solid.face_iso_intervals()` gives the same pieces as parameter intervals.

```python
NurbsCurve.spiral(axis: 'AxisLike', start: 'Point3', pitch: float, turns: float, end_radius: 'float | None' = None) -> NurbsCurve
```
A helix or spiral as a curve, as Rhino's NurbsCurve.CreateSpiral: about `axis` (a point on it and its direction, which need not be unit) from `start`, turning the right-hand way about the direction and climbing `pitch` along it each turn (negative climbs the other way, 0 is flat) for `turns` turns, its radius running linearly with the angle from `start`'s distance from the axis to `end_radius` (`None`: the same, a helix). A start on the axis takes revolve's reference direction. A C2 quintic, 16 spans a turn, through the exact spiral at every span end; its `NurbsCurve.fit_error` is its largest distance from the exact spiral. An axis direction zero or not finite, `turns` not positive and finite, `pitch` not finite, or both radii zero, raises `BuildError`.

```python
NurbsCurve.blend(a: 'NurbsCurve', a_end: bool, b: 'NurbsCurve', b_end: bool, continuity: int = 2, bulge: float = 1.0) -> NurbsCurve
```
The curve bridging `a` (at its end when `a_end`, else its start) to `b` (at its end when `b_end`, else its start), leaving `a` and arriving at `b` along their tangents: `continuity` 1 matches position and tangent (a cubic), 2 also the curvature (a quintic), 3 also the curvature's rate of change along the curve and so the torsion (G3, a septic). `bulge` (positive, 1 usual) scales how far the tangents reach. Two ends at the same point raises `BuildError`.

```python
NurbsCurve.join(curves: 'Iterable[NurbsCurve]', tolerance: float = 1e-06) -> NurbsCurve
```
`curves` joined end to end into one curve, as Rhino's JoinCurves: in the order given, each turned where needed so its start meets the previous one's end (the first one too, when only its start meets the second), within `tolerance`, and the joint placed at the midpoint of the two ends. All are raised to the highest degree among them and each runs over `k..k + 1` of the result, joined C0 — a corner stays a corner; a rational curve (an arc) keeps its points exactly. One curve gives a copy. No curves, or two ends further apart than `tolerance`, raises `BuildError`, naming the two curves and the gap.

```python
nurbsCurve.closest_point(p: Point3, max_distance: 'float | None' = None) -> CurveFoot | None
```
The `CurveFoot` nearest `p` over the curve's whole domain: its parameter `t`, the `point`, and `unique` — `False` where another point of the curve is as near (a point on a circle's axis) and `point` is a pick among them. Exact. `None` where it lies beyond `max_distance` (none, NaN or infinite: no limit, the same answer as with none). A point not finite or a negative `max_distance` raises `BuildError`.

```python
nurbsCurve.closest_points(other: 'NurbsCurve', max_distance: 'float | None' = None) -> CurvePair | None
```
The nearest points of this curve and `other`, as a `CurvePair` — side `a` this curve, `distance` 0 where they cross, and among equal distances the smallest `t_a`, then `t_b` — or `None` where they lie farther apart than `max_distance` (none, NaN or infinite: no limit). Exact. A negative `max_distance` raises `BuildError`.

```python
nurbsCurve.closest_object(items: 'Iterable[Solid | NurbsCurve | Projector | TriangleMesh | NurbsSurface | Point3]', max_distance: 'float | None' = None, tolerance: 'float | None' = None) -> NearestObject | None
```
The item of `items` nearest to this curve, as a `NearestObject`, or `None` where none lies within `max_distance` (none, NaN or infinite: no limit) or `items` is empty. Each item is a `Solid`, a `NurbsCurve`, a `Projector`, a `TriangleMesh` or a `NurbsSurface` (both answered exactly) or a point. Items are asked in order, each with the best distance so far as its limit, and once one touches the curve no later one is asked; equal distances go to the earlier item. `tolerance` (none, 0 or NaN: each solid's effective tolerance) sizes each solid's search; a projector keeps its own, and its lock is held for the whole curve query, so other threads asking it wait. An item of none of those kinds or a point not finite (each naming `item <i>`), a negative `max_distance`, a negative or infinite tolerance, or a body's own refusal raises `BuildError`.

```python
nurbsCurve.tween(other: 'NurbsCurve', count: int, method: str = 'rigid', samples: 'int | None' = None, align: bool = True, tolerance: 'float | None' = None) -> list[NurbsCurve]
```
`count` curves blending evenly from this curve to `other`, as Rhino's CreateTweenCurves family: the `i`-th at the fraction `(i + 1) / (count + 1)`. `method` says how the two are brought to one structure first. `"rigid"`, the default, searches `other` for the start and direction (64 starts on a closed curve, each both ways round; an open one both ways) whose blend bends least, divides both into `samples` equal pieces by arc length and turns and scales each piece between the samples instead of moving it straight, so the tweens keep their length and do not pinch where the curves' starts or directions disagree (a circle into a trefoil); flat curves that wind differently (a circle into a figure-eight) still pass through a cusp. Its `samples` may be left out: 64, and where rigid cannot make the tweens (curves of no length) the matching tweens instead, so the default tweens every pair `"matching"` does. `"corresponded"` does the same search and blends the samples straight. `"plain"` blends control point by control point and weight by weight, so the curves must already share degree, control-point count and knots (raises `BuildError` otherwise; Rhino answers with a curve that is not a blend). `"matching"` makes them compatible exactly, by degree elevation and knot merging, and blends in homogeneous coordinates: rational curves stay rational, and two non-rational curves blend point for point along their parameters — ask for it where the exact structure matters more than the shape. `"sampling"` divides both into `samples` equal pieces by arc length, blends the samples and fits a cubic through them; closed curves give a periodic tween. `samples` is required by `"sampling"` and `"corresponded"` and refused by `"plain"` and `"matching"`. With `align` (the default) `other` is first lined up with this curve: turned to run the same way and, for closed curves, its seam moved round to match this one's start, so the tweens do not twist; Rhino's calls leave that to the caller, `align=False` does the same, and the searching methods ignore it. `tolerance` (None: the curves' effective tolerance) decides whether a curve is closed and how closely the samples sit at their arc lengths. One curve open and the other closed, or too few samples (named by the method asked for: `rigid needs at least 4 samples`), raises `BuildError`.

```python
nurbsCurve.project_to_plane(origin: 'Point3', normal: 'Point3', direction: 'Point3 | None' = None) -> NurbsCurve
```
This curve projected onto the plane through `origin` with `normal`, along `direction` (None: the normal). Exact — the control points move, the weights stay. A direction lying in the plane raises `BuildError`.

```python
nurbsCurve.project_to_face(solid: 'Solid', face: int, direction: 'Point3', tolerance: 'float | None' = 0.001) -> NurbsCurve
```
This curve projected along `direction` onto face `face` of `solid` (its whole surface): sampled, each sample carried along the direction to the surface, fitted within `tolerance`. A sample whose ray misses the surface, or a result straying past the tolerance, raises `BuildError`.

```python
nurbsCurve.pull_to_face(solid: 'Solid', face: int, tolerance: 'float | None' = 0.001) -> NurbsCurve
```
This curve pulled onto face `face` of `solid` (its whole surface): each sample moved to its nearest surface point, fitted within `tolerance`.

```python
nurbsCurve.offset_on_sheet(solid: 'Solid', distance: float, tolerance: 'float | None' = 0.001) -> NurbsCurve
```
This curve, lying on the sheet `solid` (any of its faces, within ten times `tolerance`), offset `distance` along it: each sample walked that far across the sheet, square to the curve — left of its run seen from the outward side for a positive distance — over the seams of a joined sheet and onto the surface continued past its edge, and fitted within `tolerance`, each side of a crease apart. `fit_error` is the larger of the fit's error and the distance off the sheet. A curve that does not lie on the sheet raises `BuildError`.

```python
nurbsCurve.offset(distance: float, direction: 'Point3', tolerance: 'float | None' = None) -> NurbsCurve
```
This curve moved `distance` in space, square to its tangent and to `direction`, as Rhino's Curve.Offset: to the right of its run seen from the tip of `direction` for a positive distance, to the left for a negative one. A line, or a circular arc in a plane square to `direction`, offsets exactly (`fit_error` 0); anything else is fitted within `tolerance` (none: the effective tolerance), `fit_error` bounding the distance from the exact offset. A closed smooth curve offsets to a closed curve; a distance of 0 is a copy. A zero direction, a distance that is not finite, a corner (a kink the offset would tear at: offset a `Profile` for corner styles), a curve running along `direction`, or an offset that folds over (an arc's radius used up, a turn tighter than `distance`) raises `BuildError`.

```python
nurbsCurve.offset_normal_to_sheet(solid: 'Solid', distance: float, tolerance: 'float | None' = None) -> NurbsCurve
```
This curve, lying on the sheet `solid` (within ten times `tolerance`), moved `distance` along the sheet's normal at each of its points — off the sheet the way its faces face for a positive distance — as Rhino's OffsetNormalToSurface, and fitted within `tolerance` (none: the inputs' effective tolerance); `fit_error` bounds the distance from the exact offset. A curve off the sheet, one crossing a crease (faces whose normals differ by more than a degree), a distance that is not finite, or an offset that folds over raises `BuildError`.

```python
nurbsCurve.offset_tangent_to_sheet(solid: 'Solid', distance: float, tolerance: 'float | None' = None) -> NurbsCurve
```
This curve, lying on the sheet `solid` (within ten times `tolerance`), moved `distance` in the sheet's tangent plane, square to the curve — along the sheet's normal crossed with the curve's tangent for a positive distance, straight rather than walked across the sheet as `NurbsCurve.offset_on_sheet()` does — as Rhino's OffsetTangentToSurface. Fitted within `tolerance` (none: the inputs' effective tolerance); `fit_error` bounds the distance from the exact offset. A curve off the sheet, one crossing a crease, a distance that is not finite, or an offset that folds over raises `BuildError`, as for `NurbsCurve.offset_normal_to_sheet()`.

```python
nurbsCurve.pull_back(solid: 'Solid', face: int, tolerance: 'float | None' = 0.001) -> NurbsCurve
```
This curve, lying on face `face` of `solid` within `tolerance`, read back into the face's surface parameters, as Rhino's Pullback: a **uv curve** — a curve in the z = 0 plane whose x is `u` and y is `v` — over this curve's own domain, its point at `t` paired with this curve's at `t`. The face is its whole surface; its trims are not read. Exact where the curve runs along a parameter line and in a plane, fitted elsewhere. Across a periodic surface's seam the uv curve runs on rather than jumping a period; where the curve ends at a pole (a sphere's, a cone's apex) it meets the pole line square, and where it passes over one it gains a run along the pole line, so past that point its parameter no longer pairs with this curve's. `fit_error` is the deviation reached. A curve standing off the surface past the tolerance raises `BuildError`, naming where and how far.

```python
nurbsCurve.push_up(solid: 'Solid', face: int, tolerance: 'float | None' = 0.001) -> NurbsCurve
```
This uv curve (z = 0: x is `u`, y is `v`) carried out through face `face`'s surface of `solid`, as Rhino's Pushup: a curve in space over the same domain within `tolerance` of the surface's points along it — exact on a plane and along a parameter line (the surface's own circle, ruling or isocurve). `fit_error` is the deviation reached. A curve off the z = 0 plane, or one leaving a patch's domain on a side that does not wrap, raises `BuildError`.

```python
nurbsCurve.fit_to_face(solid: 'Solid', face: int, direction: 'Point3 | None' = None, knots: 'Iterable[float]' = (), tolerance: 'float | None' = 0.001) -> NurbsCurve
```
This curve carried onto face `face` of `solid` and fitted to the face's surface parameter it crosses, as Rhino's FitCurveToSurface. It is projected onto the surface along `direction`, or pulled (each point to its nearest) where there is none; the trace must cross the face's parameter rectangle — the box its trims span in its surface's parameters — from one side to the opposite one. The result is parametrised by the parameter it crosses: at `t` it is over `u = t` (or `v = t`), running with it rising, over the face's range, on the surface's own knots in that direction plus `knots`, at the surface's degree there (at least 3) — knot-compatible with the surface's isocurves. Where it is farther than `tolerance` from the trace, knots are added halfway along the spans still off; `fit_error` bounds the distance from the exact trace. A trace that does not cross, one that turns back, or a knot outside the range raises `BuildError`.

```python
NurbsCurve.through_on_face(solid: 'Solid', face: int, points: 'Iterable[Point3]', closed: bool = False, tolerance: 'float | None' = 0.001) -> NurbsCurve
```
A smooth curve through `points` lying on face `face` of `solid`, as Rhino's InterpolatedCurveOnSurface: each point's nearest foot on the face's surface, interpolated in its parameters (cubic, chord-length) and carried out through it within `tolerance`. Feet either side of a seam are joined the short way. `closed` runs back to the first point, smooth across the join; a ring round a cylinder closes. A point farther than `tolerance` from the surface raises `BuildError`, naming its index.

```python
NurbsCurve.through_uv_on_face(solid: 'Solid', face: int, uvs: 'Iterable[tuple[float, float]]', closed: bool = False, tolerance: 'float | None' = 0.001) -> NurbsCurve
```
A smooth curve through the surface parameters `uvs` (`(u, v)` pairs) of face `face` of `solid`, as Rhino's InterpolatedCurveOnSurfaceUV: interpolated in the parameters (cubic, chord-length) and carried out through the surface within `tolerance`. `closed` runs back to the first point; a ring whose last point is a whole period short of the first winds round a periodic surface and closes. A ring winding both parameters at once, or fewer points than the curve needs, raises `BuildError`.

```python
NurbsCurve.short_path(solid: 'Solid', face: int, a: 'tuple[float, float]', b: 'tuple[float, float]', tolerance: 'float | None' = 0.001) -> NurbsCurve
```
The shortest path on face `face`'s surface of `solid` from the surface parameters `a` to `b` (`(u, v)` pairs), as Rhino's ShortPath, within `tolerance`: a geodesic — the straight run between them in the parameters relaxed until its length settles, tried a period either way round a periodic surface and the shortest kept. It is the shortest among those starts: the quadrics' and a gentle patch's shortest path, while a hill between the points may hide a shorter way round. The face's trims are not read. `fit_error` is the deviation reached. Two equal points raises `BuildError`.

```python
nurbsCurve.is_isoparametric(solid: 'Solid', face: int, tolerance: 'float | None' = 0.0) -> tuple[str, float] | None
```
Whether this curve runs along one of face `face`'s isocurves of `solid`, as Rhino's IsIsoparametric: `("u", v)` along `u` with `v` held, `("v", u)` along `v` with `u` held, or `None` — neither, or not on the face. Read back into the face's parameters at `tolerance` (0 or `None` the solid's own), it is an isocurve where its parameter spread across the held direction is within `tolerance` in space.

```python
nurbsCurve.reverse() -> NurbsCurve
```
The same curve run the other way over the same domain.

```python
nurbsCurve.trim(t0: float, t1: float) -> NurbsCurve
```
The part from `t0` to `t1` (`t0 < t1`, both inside the domain), over `t0..t1`.

```python
nurbsCurve.extend(length: float, at_start: bool = False) -> NurbsCurve
```
This curve continued `length` past its end (or its start, `at_start=True`) along its own end polynomial: position, tangent and curvature there unchanged, and every old parameter still names its old point — the domain grows on that side only.

```python
nurbsCurve.split(params: 'Iterable[float]') -> list[NurbsCurve]
```
The pieces of this curve cut at each of `params` (any order, repeats dropped; each inside the domain), in order along it: each piece over its own stretch of the domain, the pieces joining back exactly into this curve. No parameter gives the curve itself. A parameter outside the domain raises `BuildError`.

```python
nurbsCurve.extend_kind(kind: str = 'line', length: 'float | None' = None, *, at_start=False, radius=None, to_parameter=None) -> NurbsCurve
```
This curve carried on past its end (its start, `at_start=True`) as one curve, by `length` or up to the domain end `to_parameter` (one of the two): `kind` `"smooth"` along its own end polynomial (as `NurbsCurve.extend()`), `"line"` along the end tangent (G1), or `"arc"` — round a circle of `radius` (G1), or with no radius at the end's own curvature (G2). The added stretch runs at the end's own parameter speed, so every old parameter keeps its old point. The joint is checked and read back as `NurbsCurve.joint`; an arc from a straight end, an arc past a whole turn, or a joint short of what the kind promises, raises `BuildError`.

```python
nurbsCurve.extend_to(curves: 'Iterable[NurbsCurve]' = (), surfaces: 'Iterable[NurbsSurface]' = (), solids: 'Iterable[Solid | tuple[Solid, int]]' = (), *, max_length, kind='line', radius=None, at_start=False, tolerance=None) -> NurbsCurve
```
This curve carried on (as `NurbsCurve.extend_kind()`'s `kind`, a line by default) to the first of `curves`, `surfaces` and `solids` (a solid, or a solid and one face of it) the extension meets within `max_length`: the nearest along the extension wins, and `NurbsCurve.reached` says which it was, where, and how far. A touch within `tolerance` (0 or `None`: from the curves' size and the solids' own) counts. Nothing met within `max_length` raises `BuildError`, naming what was not reached.

```python
nurbsCurve.trim_by(curves: 'Iterable[NurbsCurve]' = (), surfaces: 'Iterable[NurbsSurface]' = (), solids: 'Iterable[Solid | tuple[Solid, int]]' = (), *, picks=(), keep=True, tolerance=None) -> list[NurbsCurve]
```
The pieces of this curve between the points where `curves`, `surfaces` and `solids` cross or touch it, as Rhino's Trim: with `picks` (piece indices, or points — each picks the piece nearest it), `keep=True` keeps just the picked pieces and `keep=False` drops them; with none, every piece. A tangent touch and a near miss within `tolerance` cut; a closed curve's two pieces either side of its seam are one. Nothing crossing the curve, a pick past the last piece, or every piece dropped, raises `BuildError`.

```python
nurbsCurve.extend_on_face(solid: 'Solid', face: int, length: float, *, kind='smooth', radius=None, at_start=False, tolerance=None) -> NurbsCurve
```
This curve, lying on face `face` of `solid`, carried on `length` along the face's surface: read back into the surface's parameters, extended there by `kind` (smooth by default), and carried back out, the added stretch `length` long in space and the old curve unchanged. `NurbsCurve.fit_error` is the distance the added stretch strays from the surface, `NurbsCurve.joint` the joint. A curve off the surface by more than `tolerance`, or an extension leaving the surface's parameter domain (where, and how much room there was, said), raises `BuildError`.

```python
nurbsCurve.elevate(by: int = 1) -> NurbsCurve
```
The same curve at degree `degree + by` (the result at most 12).

```python
nurbsCurve.insert_knot(t: float, times: int = 1) -> NurbsCurve
```
The same curve, exactly, with the knot `t` (strictly inside the domain) inserted `times` times (Boehm insertion; Rhino's `Knots.InsertKnot`): more control points, every point of the curve kept. A `t` outside the domain, a `times` of 0, or a multiplicity there past the degree, raises `BuildError`.

```python
nurbsCurve.refine_knots(knots: 'Iterable[float]') -> NurbsCurve
```
The same curve, exactly, with every knot of `knots` inserted (non-decreasing, each strictly inside the domain, no multiplicity past the degree).

```python
nurbsCurve.remove_knot(t: float, times: int = 1, tolerance: 'float | None' = None) -> tuple[NurbsCurve, int]
```
Up to `times` copies of the inner knot `t` removed (Rhino's `Knots.RemoveKnots`), each only while the curve stays within `tolerance` of itself (none, 0 or NaN: the curve's effective tolerance): the curve and how many went — 0, and an unchanged copy, where none could (a knot holding a corner). A `t` that is not an inner knot, or a negative tolerance, raises `BuildError`.

```python
NurbsCurve.make_compatible(curves: 'Iterable[NurbsCurve]') -> list[NurbsCurve]
```
`curves` made compatible (Rhino's `MakeCompatible`): each reparametrised to [0, 1], raised to the highest degree among them and refined with every other's knots, so all share one degree, one knot vector and one control-point count — each the same point set it was, rational curves exactly. The ground `NurbsCurve.tween()`'s `"matching"` and a loft stand on. No curves raises `BuildError`.

```python
nurbsCurve.reparametrize(lo: float, hi: float) -> NurbsCurve
```
The same curve over the domain `[lo, hi]` (`lo < hi`), the parameter mapped affinely (Rhino's `Reparameterize`).

```python
nurbsCurve.make_uniform() -> NurbsCurve
```
The control points and weights over evenly spaced knots on the domain (Rhino's `MakeUniform`): clamped where it was clamped. The shape moves unless the knots were uniform already.

```python
nurbsCurve.non_rational() -> NurbsCurve
```
Every weight 1, the control points where they were (Rhino's `MakeNonRational`): exact where the weights were all equal, otherwise the plain B-spline of the same polygon.

```python
nurbsCurve.greville_parameters() -> list[float]
```
The Greville abscissae, one per control point: each the mean of the `degree` knots after its first — where a control point pulls hardest, and the parameters to interpolate at.

```python
nurbsCurve.greville_points() -> list[tuple[float, float, float]]
```
The curve's points at its `NurbsCurve.greville_parameters()`, one per control point.

```python
nurbsCurve.periodic(smooth: bool = True) -> NurbsCurve
```
A periodic curve (seamless, `C^(degree-1)` all round) of the same degree (Rhino's `CreatePeriodicCurve`); a closed curve's repeated last control point is dropped first. `smooth` `False` keeps the control points and weights and wraps the polygon over uniform knots on `[0, m]` for `m` points; `True` (the default) keeps close to the curve instead: a periodic curve through its Greville points on [0, 1]. Fewer than `degree + 1` distinct control points raises `BuildError`.

```python
nurbsCurve.mean(other: 'NurbsCurve', tolerance: 'float | None' = None) -> NurbsCurve
```
The curve halfway between this one and `other` (Rhino's `CreateMeanCurve`): `other` lined up with this one first (`NurbsCurve.lined_up_with()`), the two made compatible exactly and averaged — two arcs about one centre give the arc of the mean radius. `tolerance` (none, 0 or NaN: the curves' effective tolerance) decides whether each is closed. One curve closed and the other open raises `BuildError`.

```python
nurbsCurve.lined_up_with(other: 'NurbsCurve', tolerance: 'float | None' = None) -> NurbsCurve
```
This curve turned to run with `other` — an open one reversed where its ends lie crosswise to `other`'s, a closed one reversed where it goes round the other way and its seam moved to match — the same point set either way; unchanged where one is closed and the other open.

```python
nurbsCurve.directions_match(other: 'NurbsCurve', tolerance: 'float | None' = None) -> bool
```
Whether `other` runs the same way as this curve (Rhino's `DoDirectionsMatch`): two closed curves going round the same way, otherwise `other`'s ends lying along this one's rather than crosswise. A closed curve with no area raises `BuildError`.

```python
nurbsCurve.conic_type(tolerance: 'float | None' = None) -> str | None
```
Which conic this curve is, read from its points within `tolerance` (none, 0 or NaN: its effective tolerance; Rhino's `GetConicSectionType`): `"circle"`, `"ellipse"`, `"hyperbola"` or `"parabola"`, or `None` for a curve that is none (straight, not planar, off every conic). Any exact form reads the same: a circle raised to degree 5 is a circle. A negative tolerance raises `BuildError`.

```python
nurbsCurve.transform(t: 'Transform | Sequence[float]') -> NurbsCurve
```
This curve through the affine map `t` (a `Transform` or 16 numbers): its control points mapped, weights and knots kept — exact. A singular map, a projection, is allowed.

```python
nurbsCurve.degree: int  (property)
```
The curve's degree.

```python
nurbsCurve.control_points: tuple[tuple[float, float, float], ...]  (property)
```
The control points, as `(x, y, z)` triples.

```python
nurbsCurve.weights: tuple[float, ...]  (property)
```
One weight per control point; all 1 for a plain B-spline.

```python
nurbsCurve.knots: tuple[float, ...]  (property)
```
The full knot vector, `len(control_points) + degree + 1` values.

```python
nurbsCurve.domain: tuple[float, float]  (property)
```
The parameter domain `(lo, hi)`.

```python
nurbsCurve.checksum() -> int
```
The curve's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its degree, control points, weights and knots, the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. An unsigned 64-bit integer where the language has one; Java's `long` and Godot's `int` hold the same bits, Node a `BigInt`. Compare across languages as 16 hex digits.

```python
nurbsCurve.memory_estimate() -> int
```
About how many bytes the curve holds (Rhino's `MemoryEstimate`): its control points, weights and knots.

```python
nurbsCurve.is_rational: bool  (property)
```
Whether the weights differ: a true NURBS rather than a plain B-spline.

```python
nurbsCurve.is_closed: bool  (property)
```
Whether the curve ends where it starts (to `1e-10` of its size).

```python
nurbsCurve.point(t: float) -> tuple[float, float, float]
```
The point at parameter `t`; a `t` outside the domain raises `BuildError`.

```python
nurbsCurve.derivatives(t: float, order: int = 2) -> list[tuple[float, float, float]]
```
The point and its derivatives at `t` up to `order` (at most 8): `[C, C', C'', ...]`.

```python
nurbsCurve.curvature(t: float) -> Curvature
```
The `Curvature` and Frenet frame at `t`. A point where the curve has no tangent raises `BuildError`.

```python
nurbsCurve.recognize(tolerance: 'float | None' = None) -> CurveRecognition
```
This curve as a line segment, a circle or arc, or an ellipse or elliptic arc within `tolerance` (Rhino's `TryGetLine`/`TryGetArc`/`TryGetCircle`/`TryGetEllipse` and `TryGetPlane`, OCCT's `GeomConvert_CurveToAnaCurve`), with the plane it lies in, as a `CurveRecognition`. `tolerance` `None` is the curve's effective tolerance.

```python
nurbsCurve.reduce_degree(degree: int, tolerance: 'float | None' = None) -> NurbsCurve
```
This curve lowered to `degree` within `tolerance` (ACIS's `bs3_curve_reduce`): a non-rational B-spline over the same domain with the same ends; its `fit_error` is the largest distance between the two at equal parameters. `tolerance` `None` is the curve's effective tolerance. A degree of 0 or not below this one's, or a tolerance no fit reaches, raises `BuildError`.

```python
nurbsCurve.set_end_condition(end: str, point, tangent=None, curvature=None) -> NurbsCurve
```
This curve with one end set, as Rhino's NurbsCurve.SetEndCondition: `end` (`"start"` or `"end"`) moved to `point`; with `tangent`, its tangent turned to that direction (the way the curve runs; the first derivative keeps its length); with `curvature` too, its curvature vector made that (its part along the tangent dropped). Only the first one, two or three control points from that end move, the weights staying; where the curve has too few control points for them to stay clear of the other end, knots are inserted at this end first, so the other end's point, tangent and curvature never change. A curvature without a tangent or on a degree-1 curve, a tangent with no direction, or numbers that are not finite raises `BuildError`.

```python
nurbsCurve.torsion(t: float) -> float
```
The torsion at `t`: how fast the osculating plane turns about the tangent per unit length, positive for a right-handed helix, 0 where the curve is straight or planar. A `t` outside the domain or a point with no tangent raises `BuildError`.

```python
nurbsCurve.curvature_derivative(t: float) -> float
```
How fast the curvature changes along the curve at `t`, per unit length (dk/ds) — Onshape's `evEdgeCurvatureDerivative`: exact, from the first three derivatives; where the curve is straight (an inflection), the rate the curvature's size grows from zero. A `t` outside the domain or a point with no tangent raises `BuildError`.

```python
nurbsCurve.perpendicular_frames(ts: 'Iterable[float]') -> list[Frame]
```
Rotation-minimising frames at the parameters `ts`, one `Frame` each: the origin on the curve, x the unit tangent, y and z turned about it no more than the curve turns them — propagated from the curve's start, so a frame is the same whichever others are asked for. An empty list gives an empty list; a parameter outside the domain or a point with no tangent raises `BuildError`.

```python
nurbsCurve.length(accuracy: float = 0.0) -> Length
```
The curve's length as a `Length`, to the relative `accuracy` (0 asks for the default).

```python
nurbsCurve.length_between(t0: float, t1: float, accuracy: float = 0.0) -> Length
```
The length over `[t0, t1]` of the curve's parameter as a `Length`, as Rhino's GetLength(subdomain), to the relative `accuracy` (0 asks for the default). A range running backwards or outside the domain raises `BuildError`.

```python
nurbsCurve.point_at_length(s: float, accuracy: float = 0.0) -> At
```
The point at arc length `s` from the start, as an `At` (`segment` empty).

```python
nurbsCurve.point_at_normalized_length(f: float, accuracy: float = 0.0) -> At
```
The point at the fraction `f` of the curve's length, `f` in `[0, 1]`, as an `At`, as Rhino's PointAtNormalizedLength (its `parameter` is NormalizedLengthParameter's answer). 0 is the start and 1 the end exactly.

```python
nurbsCurve.points_at_normalized_lengths(fs: 'Iterable[float]', accuracy: float = 0.0) -> list[At]
```
The points at each fraction of `fs` of the curve's length, as `At` samples in the order given, over one measure of it, as Rhino's NormalizedLengthParameters.

```python
nurbsCurve.divide_by_count(n: int, accuracy: float = 0.0) -> list[At]
```
The curve in `n` pieces of equal arc length: `n + 1` `At` samples, `n` for a closed curve (its start not repeated).

```python
nurbsCurve.divide_by_length(step: float, accuracy: float = 0.0) -> list[At]
```
Samples every `step` of arc length from the start; the last piece is whatever is left, and a closed curve never repeats its start.

```python
nurbsCurve.divide_equidistant(distance: float) -> list[At]
```
Points along the curve each `distance` in a straight line from the one before, as Rhino's DivideEquidistant, each an `At`: the first the curve's start, each next the first point further on that is `distance` from the last, until none is; a closed curve does not wrap. Each point's `error` is how far its chord is from `distance`.

```python
nurbsCurve.divide_as_contour(start: 'Point3', end: 'Point3', interval: float) -> list[At]
```
Where the curve crosses the planes square to `end - start` through `start` and every `interval` on towards `end`, as Rhino's DivideAsContour, each an `At` in the curve's parameter order; a plane the curve lies in gives none. Each point's `error` is its distance from its plane.

```python
nurbsCurve.mass(accuracy: float = 0.0) -> LengthMass
```
The curve's length mass properties per unit length density as a `LengthMass`, as Rhino's LengthMassProperties, to the relative `accuracy` (0 asks for the default).

```python
nurbsCurve.plane_hits(origin: 'Point3', normal: 'Point3') -> list[At]
```
Where the curve crosses the plane through `origin` with `normal`, in parameter order, each an `At` whose `error` is the point's distance from the plane. A curve lying in the plane raises `BuildError`; a touch that does not cross is not listed.

```python
nurbsCurve.face_hits(solid: 'Solid', face: int, tolerance: 'float | None' = 0.001) -> list[At]
```
Where the curve crosses face `face` of `solid` (its whole surface), within `tolerance` of it, in parameter order, each an `At` whose `error` is the point's distance from the surface. A touch that does not cross is not listed.

```python
nurbsCurve.curve_hits(other: 'NurbsCurve', tolerance: 'float | None' = None) -> list[CurveCurveHit]
```
Where this curve and `other` meet within `tolerance` (Rhino's `Intersection.CurveCurve`, in space): crossings, touches and overlaps, in order along this curve, with the parameters on both, one `CurveCurveHit` each. Exact: a stretch of this curve is dropped only where its Bezier hull proves it farther than `tolerance` from `other`; an overlap is a flat stretch within it (a shallow crossing or a tangency is one point). Meetings closer than the tolerance merge. `tolerance` `None` is the effective tolerance. An invalid curve raises `BuildError`.

```python
nurbsCurve.deviation(other: 'NurbsCurve', tolerance: 'float | None' = None) -> CurveDeviation
```
How far apart this curve and `other` run (Rhino's `Curve.GetDistancesBetweenCurves`), as a `CurveDeviation`: the largest distance from a point of either curve to the other, within `tolerance` of the true one, and the smallest, exact. `tolerance` `None` is the effective tolerance. An invalid curve raises `BuildError`.

```python
nurbsCurve.comb(n: int = 64, scale: float = 1.0) -> list[tuple[tuple[float, float, float], tuple[float, float, float]]]
```
A curvature comb to draw: at `n + 1` even parameters, the curve point and that point moved by `-scale * kappa * normal`, out of the bend. Straight stretches give zero teeth.

```python
nurbsCurve.inflections() -> list[At]
```
Where the curvature turns from one side to the other, in parameter order, each an `At` (`error` zero): the comb flipping sides. Empty for a curve that bends one way only — what a test of a design line asks for.

```python
nurbsCurve.knot_continuity() -> KnotContinuity
```
How smoothly the curve runs through its own knots (a closed curve's seam among them), as a `KnotContinuity`: the largest turn of its tangent and the largest jump of its curvature.

```python
nurbsCurve.fit_error  (attribute)
```
On a curve from `NurbsCurve.fit()`, `NurbsCurve.fair()`, `NurbsCurve.faired()`, `NurbsCurve.spiral()`, `NurbsCurve.face_isocurves()`, a `SectionCurve`, `NurbsCurve.project_to_face()`, `NurbsCurve.pull_to_face()`, an offset (`NurbsCurve.offset()`, `NurbsCurve.offset_normal_to_sheet()`, `NurbsCurve.offset_tangent_to_sheet()`) or one of the curves on a face (`NurbsCurve.pull_back()`, `NurbsCurve.push_up()`, `NurbsCurve.fit_to_face()`, `NurbsCurve.through_on_face()`, `NurbsCurve.through_uv_on_face()`, `NurbsCurve.short_path()`) or `NurbsCurve.from_equation()`, the largest distance found between it and what it was fitted to; `None` on any other.

```python
nurbsCurve.samples  (attribute)
```
On a curve from `NurbsCurve.from_equation()`, how many samples of the formulas it was fitted to; `None` on any other.

```python
nurbsCurve.joint  (attribute)
```
On a curve from `NurbsCurve.extend_kind()`, `NurbsCurve.extend_to()` or `NurbsCurve.extend_on_face()`, how it runs across the joint to its extension, as a `CurveJoint`; `None` on any other.

```python
nurbsCurve.reached  (attribute)
```
On a curve from `NurbsCurve.extend_to()`, what it was carried to, as a `CurveReach`; `None` on any other.

### HealthReport

```python
class HealthReport
```

What is wrong with a body, as plain data: what `Solid.health()` returns. Nothing in it moves the body. It lists the free edges (the sides only one face bounds) and the wires they chain into, the features below the tolerance, the loose edges, what sewing would join and leave, and, if asked for, where the body's mesh cracks. The tolerance is an absolute length, as Rhino's model tolerance is; it is reported back as used.

```python
healthReport.tolerance  (attribute)
```
The length below which a feature is small and a gap closes, as used: by default `1e-4` times the body's diagonal. A value that is not finite and positive (NaN, infinite, zero or negative) takes the default.

```python
healthReport.rounding  (attribute)
```
The rounding the body's vertices are merged at, as used.

```python
healthReport.extent  (attribute)
```
The body's diagonal, the length the default tolerance is a fraction of.

```python
healthReport.free_edges  (attribute)
```
The free edges, as `FreeEdge` rows, each wire's edges together and in order.

```python
healthReport.wires  (attribute)
```
The chains the free edges make end to end, as `FreeWire` rows.

```python
healthReport.small  (attribute)
```
The features below the tolerance, as `SmallFeature` rows.

```python
healthReport.loose_edges  (attribute)
```
How many shared edges are loose: the two faces' sides along the edge lie further apart than the larger of the tolerance the body recorded for the edge and the one given.

```python
healthReport.worst_loose  (attribute)
```
The widest such gap; 0 when no edge is loose.

```python
healthReport.sew_pairs  (attribute)
```
How many pairs of free edges `Brep.sew` (or `Solid.join_sheets()`) would join: those with `shared_ends` 2.

```python
healthReport.sew_refused  (attribute)
```
How many groups of free edges it would leave free.

```python
healthReport.sew_worst_gap  (attribute)
```
The widest gap it would sew.

```python
healthReport.cracks  (attribute)
```
Where the body's mesh cracks, as a `Cracks`; `None` unless the call asked for the mesh. Cracks are only counted on a closed body: for an open one the census is empty by design, so `watertight` false beside no edges means "not asked", not "nothing found".

```python
healthReport.worst_gap: float  (property)
```
The widest gap between a free edge and its partner. A rim has no true partner, so it reads as a gap the size of the part.

```python
healthReport.wire_edges(wire: int) -> tuple[FreeEdge, ...]
```
The free edges of one wire, by its number in `wires`, in order.

### FreeEdge

```python
class FreeEdge
```

One free edge: a side only one face bounds, with its nearest partner. The partner is the nearest free edge other than a neighbour on its own wire, so the rim of a sheet reads as a gap the size of the part rather than as a crack, and a real seam reads as a small gap. The partner is a row index into `free_edges`.

```python
freeEdge.trim  (attribute)
```
The face's side this is.

```python
freeEdge.edge  (attribute)
```
The edge it lies on; `None` for a side that has no edge.

```python
freeEdge.face  (attribute)
```
The face it bounds.

```python
freeEdge.wire  (attribute)
```
The free wire it is on: a row of `wires`.

```python
freeEdge.partner  (attribute)
```
The nearest free edge across the gap, as an index into `free_edges`; `None` if there is none.

```python
freeEdge.shared_ends  (attribute)
```
How many of its two ends it shares with the partner: 2 is what `Brep.sew` joins.

```python
freeEdge.length  (attribute)
```
Its length.

```python
freeEdge.gap  (attribute)
```
The distance to the partner; infinite without one.

### FreeWire

```python
class FreeWire
```

A chain of free edges end to end.

```python
freeWire.first  (attribute)
```
The row of `free_edges` it starts at: its edges are the rows `first` to `first + count`.

```python
freeWire.count  (attribute)
```
How many free edges it holds.

```python
freeWire.closed  (attribute)
```
Whether it closes on itself.

```python
freeWire.length  (attribute)
```
Its total length.

```python
freeWire.widest_gap  (attribute)
```
The widest gap from any of its edges to a partner.

### SmallFeature

```python
class SmallFeature
```

Something below the tolerance.

```python
smallFeature.kind  (attribute)
```
What it is: `short_edge`, `collapsed_edge`, `sliver_face`, `tiny_face`, `tiny_body` or `small_hole` (an inner loop whose edges are all free, below the tolerance in area or width: a pinhole in an open sheet; a hole with walls is not one).

```python
smallFeature.index  (attribute)
```
Its edge, face or body number; a small hole's is its loop number.

```python
smallFeature.size  (attribute)
```
How small it is.

### Cracks

```python
class Cracks
```

What a mesh of the body shows, asked for with `mesh=True`: the call meshes the body. Only a closed body is counted: an open one's census is empty by design, as its rim is not a crack.

```python
cracks.watertight  (attribute)
```
Whether the mesh has no open or folded edge.

```python
cracks.open  (attribute)
```
How many mesh edges only one triangle uses.

```python
cracks.folded  (attribute)
```
How many mesh edges more than two triangles use.

```python
cracks.crossings  (attribute)
```
How many pairs of triangles pass through each other.

```python
cracks.edges  (attribute)
```
The body's edges the cracks lie along.

### HealReport

```python
class HealReport
```

What `Solid.heal()` did, as plain data: the fixes it made, the small features it left and why, and the body's health before and after at the tolerance it healed at. Indices are the input body's.

```python
healReport.tolerance  (attribute)
```
The tolerance it healed at, as used: by default `1e-4` times the body's diagonal.

```python
healReport.moved  (attribute)
```
The furthest any trim the result keeps moved, measured: the edited trims against the originals. Not the same measure as a `HealFix`'s `moved`, which is how far that fix's merged vertices moved: a curve can move further than its ends, and the trims of a dropped edge are not measured at all, so either can be the larger.

```python
healReport.guarded  (attribute)
```
Whether the guard refused a fix: the full result was worse (less closed, more free or non-manifold edges, or no faces left), so the face pass's fixes were refused and the rest kept, or, if that was still worse, every fix was refused and the body came back as it was. Refused fixes are listed as `body_guard`.

```python
healReport.fixes  (attribute)
```
What was done, as `HealFix` rows, in the order it was done. A short edge removed as part of a face is that face's fix and is not listed again.

```python
healReport.refused  (attribute)
```
What `health` listed as small and was left, as `HealRefusal` rows.

```python
healReport.small_before  (attribute)
```
How many small features `health` listed on the input.

```python
healReport.small_after  (attribute)
```
How many it lists on the result.

```python
healReport.free_before  (attribute)
```
The input's free edges (sides only one face bounds).

```python
healReport.free_after  (attribute)
```
The result's free edges.

```python
healReport.closed_before  (attribute)
```
Whether the input was closed.

```python
healReport.closed_after  (attribute)
```
Whether the result is closed.

```python
healReport.nonmanifold_before  (attribute)
```
The input's edges three or more faces share.

```python
healReport.nonmanifold_after  (attribute)
```
The result's.

### HealFix

```python
class HealFix
```

One small feature removed.

```python
healFix.kind  (attribute)
```
What it was, as `SmallFeature`'s `kind`.

```python
healFix.index  (attribute)
```
Its edge, face or loop number in the input, as `health` gave it.

```python
healFix.size  (attribute)
```
How small it was.

```python
healFix.moved  (attribute)
```
How far the vertices this fix merged moved. The report's own `moved` is a second measure, how far any surviving trim moved, measured; either can be the larger.

### HealRefusal

```python
class HealRefusal
```

One small feature left, and why.

```python
healRefusal.kind  (attribute)
```
What it is, as `SmallFeature`'s `kind`.

```python
healRefusal.index  (attribute)
```
Its edge, face or loop number in the input.

```python
healRefusal.why  (attribute)
```
`would_empty_loop` (removing the edge would leave a loop with no trims: the face pass's case), `closed` (both ends already one vertex: a tiny closed curve), `seam` (one face uses the edge twice), `chain` (the vertices to merge span more than the tolerance), `neighbours_part` (a sliver's two long sides part by more than the tolerance), `uneven` (a sliver's long edges are not two, one per side), `non_manifold` (a sliver side three or more trims share), `has_holes` (the sliver or tiny face has inner loops), `body_guard` (the guard refused the fix), `toggled` (its kind switched off) or `unsupported` (a tiny body, which healing never removes).

```python
healRefusal.figure  (attribute)
```
The width of a `chain`, the gap of `neighbours_part`; 0 otherwise.

### RecognizeReport

```python
class RecognizeReport
```

What `Solid.recognize()` did, as plain data: the faces and edges given an analytic kind, the faces left free-form and why, and the tolerance it fitted to. Faces and edges are numbered as in the body, before and after alike.

```python
recognizeReport.tolerance  (attribute)
```
The tolerance it fitted to, as used: by default `1e-6` of the body's extent.

```python
recognizeReport.faces  (attribute)
```
The faces given an analytic kind, as `RecognizedFace` rows.

```python
recognizeReport.refused  (attribute)
```
The free-form faces left, as `RecognizeRefusal` rows.

```python
recognizeReport.edges  (attribute)
```
The edges whose curve was given an analytic kind, as `RecognizedEdge` rows, in edge order.

```python
recognizeReport.edges_left  (attribute)
```
How many edges were left on a free-form curve.

```python
recognizeReport.worst_face  (attribute)
```
The furthest any face taken lies from its analytic surface; 0 when none was taken.

```python
recognizeReport.worst_edge  (attribute)
```
The furthest any edge taken lies from its analytic curve; 0 when none was taken.

### RecognizedFace

```python
class RecognizedFace
```

One face given an analytic kind.

```python
recognizedFace.face  (attribute)
```
Its face number, the same before and after.

```python
recognizedFace.kind  (attribute)
```
`plane`, `cylinder`, `cone`, `sphere` or `torus`.

```python
recognizedFace.deviation  (attribute)
```
The furthest any sample of the face or point of its edges lies from the analytic surface.

### RecognizeRefusal

```python
class RecognizeRefusal
```

One face left free-form, and why.

```python
recognizeRefusal.face  (attribute)
```
Its face number.

```python
recognizeRefusal.why  (attribute)
```
`no_kind` (no kind fits within the tolerance), `mixed_normals` (its normals point both ways), `parameter_trims` (a trim in its surface's parameters could not be lifted to space) or `too_few_samples`.

```python
recognizeRefusal.closest  (attribute)
```
For `no_kind`, the deviation of the kind that came closest; `None` otherwise.

### RecognizedEdge

```python
class RecognizedEdge
```

One edge whose curve was given an analytic kind.

```python
recognizedEdge.edge  (attribute)
```
Its brep edge id, as `edge_tolerance` takes one.

```python
recognizedEdge.kind  (attribute)
```
`line`, `circle` or `ellipse`.

```python
recognizedEdge.deviation  (attribute)
```
The furthest any point of the curve or the edge lies from the analytic curve.

### JoinReport

```python
class JoinReport
```

What `Solid.join_sheets()` did.

```python
joinReport.sewn  (attribute)
```
Edges sewn: each is two naked edges become one shared edge.

```python
joinReport.worst_gap  (attribute)
```
The widest gap between two sewn edges; 0 where every edge met exactly.

```python
joinReport.naked_before  (attribute)
```
Edges bordered by one face before the sewing.

```python
joinReport.naked_after  (attribute)
```
Edges bordered by one face after it: 0 for a closed result.

```python
joinReport.refused  (attribute)
```
Groups of naked edges sharing both ends that were left apart: too far apart, or three or more.

```python
joinReport.turned  (attribute)
```
Faces whose sense the join turned.

```python
joinReport.closed  (attribute)
```
Whether the result is closed — every edge bordered twice — and so a solid.

### SpunProfile

```python
class SpunProfile
```

What `spun_profile` found.

```python
spunProfile.profiles  (attribute)
```
The closed profiles, outer loops counter-clockwise and holes clockwise.

```python
spunProfile.deviation  (attribute)
```
The worst distance of a fitted piece from the exact outline; 0 when nothing was fitted.

```python
spunProfile.fitted  (attribute)
```
How many pieces were fitted rather than exact.

### SymmetryReport

```python
class SymmetryReport
```

What `Solid.mirror_join()` did, and how well the seam on the plane meets. The curvature is the largest difference of the two sides' normal curvatures in any one direction: across a mirror the curvature square to the seam is always equal, and what can differ is the twist along it.

```python
symmetryReport.seams  (attribute)
```
Edges on the plane, each one face of the half and one of its mirror.

```python
symmetryReport.squared  (attribute)
```
Faces of the half squared to the plane.

```python
symmetryReport.moved  (attribute)
```
The furthest any control point moved squaring them.

```python
symmetryReport.gap  (attribute)
```
The seam's largest gap between the two sides (G0).

```python
symmetryReport.angle  (attribute)
```
The seam's largest angle between the two sides' normals, in radians (G1).

```python
symmetryReport.curvature  (attribute)
```
The seam's largest difference of normal curvature in any one direction (G2).

```python
symmetryReport.naked  (attribute)
```
Naked edges left on the body: the half's own boundary off the plane, and any edge on it with no mirror to sew to.

### DetectedFeature

```python
class DetectedFeature
```

One feature `Solid.detect_features()` found.

```python
detectedFeature.kind  (attribute)
```
What it is: a hole, a round, a chamfer, a boss, a pocket or a notch blend.

```python
detectedFeature.faces  (attribute)
```
Its faces, ascending.

```python
detectedFeature.size  (attribute)
```
A hole's diameter, a round's or a notch blend's radius, a chamfer's distance, a boss's or a pocket's largest extent.

### PatternReport

```python
class PatternReport
```

What `Solid.pattern()` or `Solid.pattern_feature()` did.

```python
patternReport.instances  (attribute)
```
Instances placed, after the skips.

```python
patternReport.booleans  (attribute)
```
Booleans run: copies apart from each other share one.

```python
patternReport.missed  (attribute)
```
Copies of a feature's tool sharing no volume with the body: dropped for a cut, kept as a body of their own for a join.

### FillReport

```python
class FillReport(NamedTuple)
```

What `Solid.fill_pattern()` did, as a named tuple: the copies placed (`instances`), the grid points inside the face whose copy would cross its edges or margin (`skipped`), the `booleans` run, and the copies placed that `missed` the body.

### HoleSeriesResult

```python
class HoleSeriesResult(NamedTuple)
```

What `hole_series` did, as a named tuple, each list in the order the bodies were given: the `bodies` (drilled, or as they were where the axis missed them), each one's part in the series (`roles`: `"start"`, `"middle"`, `"end"` or `"missed"`) and its entry distance along the axis from the point (`entries`, NaN for a body missed).

### TappedSeriesResult

```python
class TappedSeriesResult(NamedTuple)
```

What `hole_series` with a thread did: `HoleSeriesResult`'s `bodies`, `roles` and `entries`, and each body's thread length along the axis (`thread_depths`, NaN but for the end).

### AssemblySeriesResult

```python
class AssemblySeriesResult(NamedTuple)
```

What `Assembly.hole_series()` did, per part in `Assembly.parts()`' order: its path (`parts`), its role (`roles`: `"start"`, `"middle"`, `"end"` or `"missed"`) and its entry distance along the axis (`entries`, NaN for a part missed).

### CloudPoint

```python
class CloudPoint(NamedTuple)
```

One point of `Solid.point_cloud()`, as a named tuple: the `point` on its face's exact surface, the face's outward unit `normal` there, and the `face`'s index.

### EdgeDeviation

```python
class EdgeDeviation(NamedTuple)
```

One row of `Solid.edge_deviations()`, as a named tuple: the `edge` (an index into the list `fillet` takes), the `face` it bounds, the largest `deviation` between the edge's 3D curve and its pcurve on the face (or the face's surface where it has none), the 3D curve's `parameter` where it is reached, and the pcurve's there (`pcurve_parameter`, NaN where the edge has no pcurve).

### MidSurface

```python
class MidSurface(NamedTuple)
```

What `Solid.mid_surface()` made of a thin body, as a named tuple: the mid-surface `sheet`, one `MidPatch` per face of it (`patches`), and the body faces it could not match (`unmatched`) — neither paired with an opposite face nor a side within a wall's thickness of one.

### MidPatch

```python
class MidPatch(NamedTuple)
```

One patch of `Solid.mid_surface()`'s sheet, as a named tuple: its `face` of the sheet, the body's face it was offset from (`source`), the first body face facing that one across the wall (`partner`), the wall's `thickness` there and the patch's `area`.

### ContiguousPair

```python
class ContiguousPair(NamedTuple)
```

Two free edges running along one another (`contiguous_edges`), as a named tuple: each edge's body (`body_a`, `body_b`: indices into the bodies given), its index into that body's edges (`edge_a`, `edge_b`) and the face it borders (`face_a`, `face_b`); the widest `gap` over the stretch they share, that stretch's length (`overlap`), and `full` where each lies along the whole of the other — sewable as it is — rather than only part.

### CurveCurveHit

```python
class CurveCurveHit(NamedTuple)
```

One place two curves meet (`NurbsCurve.curve_hits()`), as a named tuple: a point (`overlap` `False`; `a0 == a1`, `b0 == b1`) or an overlap, the stretch `a0 .. a1` of the curve asked lying along the other from `b0` to `b1` (`b1 < b0` where they run opposite ways). `touch` is a point where the tangents are parallel (within 1e-3 in sine). `point_a0` and `point_a1` lie on the curve asked at `a0` and `a1`, `point_b0` and `point_b1` on the other at `b0` and `b1`; `distance` is the least gap at the meeting (0 for a crossing).

### CurveDeviation

```python
class CurveDeviation(NamedTuple)
```

How far apart two curves run (`NurbsCurve.deviation()`), as a named tuple: the largest distance from a point of either curve to the other, `max_distance`, between `max_a` (at `max_t_a` on the curve asked) and `max_b` (at `max_t_b` on the other), within the tolerance of the true one; and the smallest, `min_distance`, between `min_a` and `min_b` at `min_t_a` and `min_t_b`, exact.

### FaceHit

```python
class FaceHit(NamedTuple)
```

One place a curve or a ray meets a solid's face (`Solid.curve_hits()`, `Solid.ray_hits()`), as a named tuple: `kind` `"cross"`, `"touch"` or `"overlap"` (the curve running along the face from `t0` to `t1`; for a cross or a touch `t0 == t1`), the `face`, the curve's points `point0` and `point1` at `t0` and `t1`, the face's `uv0` and `uv1` there (`None` where the foot lies on the face's boundary), the least `distance`, and the face's unit outward `normal` at `point0`.

### Surface

```python
class Surface
```

A surface as data, unbounded: what `Solid.face_geometry()` reads off a face, or an analytic one made here to intersect. `kind` is `"plane"`, `"cylinder"`, `"cone"`, `"sphere"`, `"torus"`, `"nurbs"`, `"revolution"`, `"extrusion"` or `"other"`. `frame`: a plane's own frame, z its normal; a cylinder's, cone's or torus's z is its axis; a sphere's origin its centre; a revolution's origin on its axis, z along it; an extrusion's origin the profile's start, z its direction. A cylinder's and a sphere's `radius`; a cone's `radius` at the frame's origin and `half_angle` (radians: the radius grows by its tangent per unit along z); a torus's `major` and `minor`. A revolution's and an extrusion's `profile` (a `NurbsCurve` in world coordinates); an extrusion's `direction` (the vector the profile slides along, its length included); a NURBS face's `nurbs`. `reversed`: the face's outward side is against the surface's own normal. Fields a kind does not use are `None`. Immutable.

```python
surface.kind  (attribute)
```
The surface's kind, as a word.

```python
surface.frame  (attribute)
```
Its frame, as the class text says; `None` for a NURBS or other surface.

```python
surface.radius  (attribute)
```
A cylinder's or sphere's radius, a cone's at its frame's origin.

```python
surface.half_angle  (attribute)
```
A cone's half-angle, in radians.

```python
surface.major  (attribute)
```
A torus's major radius.

```python
surface.minor  (attribute)
```
A torus's minor radius.

```python
surface.reversed  (attribute)
```
Whether the face's outward side is against the surface's own normal.

```python
surface.profile  (attribute)
```
A revolution's or extrusion's profile, an exact `NurbsCurve` in world coordinates.

```python
surface.direction  (attribute)
```
An extrusion's direction: the vector the profile slides along, its length included.

```python
surface.nurbs  (attribute)
```
A NURBS face's surface, a `NurbsSurface`.

```python
Surface.plane(frame: 'FrameLike') -> Surface
```
The plane of `frame`.

```python
Surface.cylinder(frame: 'FrameLike', radius: float) -> Surface
```
The cylinder of `radius` about `frame`'s z.

```python
Surface.cone(frame: 'FrameLike', radius: float, half_angle: float) -> Surface
```
The cone of `radius` on `frame`'s x-y plane, widening by `tan(half_angle)` per unit along its z.

```python
Surface.sphere(frame: 'FrameLike', radius: float) -> Surface
```
The sphere of `radius` about `frame`'s origin.

```python
Surface.torus(frame: 'FrameLike', major: float, minor: float) -> Surface
```
The torus of `major` and `minor` radii about `frame`'s z.

```python
surface.axis: Ray | None  (property)
```
A cylinder's, cone's, torus's or revolution's axis as a `Ray`; `None` for any other kind.

```python
surface.intersect(other: 'Surface', tolerance: 'float | None' = None) -> list[SurfaceHit]
```
Where this surface and `other` meet, both analytic (Rhino's exact pairs `PlanePlane`, `PlaneSphere`, `SphereSphere`; OCCT's `IntAna`), as `SurfaceHit`s: lines, circles and ellipses in closed form, contact points, a coincident pair, and the other branches (open conics, quadric pairs) traced within `tolerance` (`None`: the effective tolerance). Empty: they do not meet. A NURBS, revolution or extrusion side raises `BuildError` — `NurbsSurface.intersect()` takes those.

### SurfaceHit

```python
class SurfaceHit(NamedTuple)
```

One meeting of two surfaces (`Surface.intersect()`). `kind` is `"line"` (`point` on it, nearest the first surface's origin, and its unit `direction`), `"circle"` (`frame`, `radius`), `"ellipse"` (`frame`, `r1` along its x, `r2` along its y), `"point"` (a contact no curve passes through), `"coincident"` (the two are one surface; `separation` a lower bound on the worst gap) or `"curve"` (an open conic or a traced branch). `tangent` is `True` where the normals agree along it. `curve` is the meeting as an exact `NurbsCurve` for every curve kind (a line over the reach the answer was taken at). Fields a kind does not use are `None`.

### EntityDistance

```python
class EntityDistance(NamedTuple)
```

The least distance between two chosen entities (`Solid.entity_distance()`): `distance`, the point on each side (`point_a`, `point_b`), each side's two parameters (`parameters_a`, `parameters_b`: a face's `u v`, an edge's `t` — the one `Edge.curve` uses — and NaN, NaN NaN for a vertex or a body), `error` — how far `distance` may lie above the true least distance: 0 for the exact pairs, the tolerance where a mesh seeded the search — and `refined`: `False` where that search fell back to the mesh's answer (then within `[d - 2/3 tolerance, d + tolerance]` of the true `d`).

### Shell

```python
class Shell(NamedTuple)
```

One shell of a solid (`Solid.shells`): its `index`, its `kind` — `"outer"`, `"void"` or `"open"` — and its `faces`, the face indices ascending.

### Loop

```python
class Loop(NamedTuple)
```

One loop of a face (`Solid.face_loops()`): the `face`, its `index` among the face's loops, its `kind` — `"outer"` where it bounds the face (a band's two rims are both outer) or `"inner"` for a hole — its `coedges` (`Coedge`) along the walk, the face's material on the left, and the `edges` round it in the loop's order (an edge stored as pieces given once; a coedge with no edge left out).

### Coedge

```python
class Coedge
```

One use of an edge by a face's loop (`Loop`), along the loop's walk. `face`, `loop` and `index` place it. `edge` is the edge row it lies on, `None` for one with no exact curve or a singular one collapsed to a point. `sense` is `True` where it runs along its edge's own direction, `start` and `end` the vertex rows of its ends in its own direction (`None` where none). `degenerate` is `True` where it collapses to a point in space (a cone's apex, a sphere's pole). `trim_type` is `"unknown"`, `"boundary"` (its edge has one face), `"mated"` (two), `"seam"` (both sides one face) or `"singular"`. `iso` is where it lies in the face's parameter box: `"none"`, `"u_iso"` (`u` constant), `"v_iso"`, `"west"` (`u` at its least), `"south"`, `"east"`, `"north"`. Its curves are `Coedge.pcurve()` and `Coedge.curve()`. Immutable.

```python
coedge.pcurve() -> NurbsCurve
```
This coedge as a curve in the face's own `(u, v)`, as `Solid.coedge_pcurve` gives it.

```python
coedge.curve() -> NurbsCurve
```
This coedge's piece of curve in space, as `Solid.coedge_curve` gives it.

```python
coedge.face  (attribute)
```
The face the loop belongs to.

```python
coedge.loop  (attribute)
```
The loop's index among the face's loops.

```python
coedge.index  (attribute)
```
This coedge's place along its loop.

```python
coedge.edge  (attribute)
```
The edge row it lies on; `None` for one with no exact curve or a singular one.

```python
coedge.sense  (attribute)
```
`True` where it runs along its edge's own direction, `False` against.

```python
coedge.start  (attribute)
```
The vertex row at its start, in its own direction; `None` where none.

```python
coedge.end  (attribute)
```
The vertex row at its end, in its own direction; `None` where none.

```python
coedge.degenerate  (attribute)
```
`True` where it collapses to a point in space (a cone's apex, a sphere's pole).

```python
coedge.trim_type  (attribute)
```
`"unknown"`, `"boundary"`, `"mated"`, `"seam"` or `"singular"`, as the class text says.

```python
coedge.iso  (attribute)
```
Where it lies in the face's parameter box, a word from the class text.

### FaceFlags

```python
class FaceFlags(NamedTuple)
```

A face's flags (`Solid.face_flags()`). `periodic_u` and `periodic_v` are `True` where its surface closes on itself that way, `period_u` and `period_v` the period (2 pi for a cylinder's, cone's, sphere's or torus's `u`; `None` where not periodic). `reversed`: its outward side is against its surface's normal. `cap` is `None`, `"start"` or `"end"`: the cap plane of the extrusion or partial revolution that built it, which edits of the solid alone keep and booleans do not. `singular_u` and `singular_v`: a side of its parameter box collapses to a point (a cone's apex, a sphere's pole).

### EdgeFlags

```python
class EdgeFlags(NamedTuple)
```

An edge's flags (`Solid.edge_flags()`): `closed` where its two ends are one vertex, `seam` where both its sides are one face, `faces` how many faces it borders (0 a wire edge, 1 naked, 2 mated, more non-manifold) and `degenerate` (always `False` for an edge: a collapsed coedge says so in `Coedge.degenerate`).

### AttributeValue

```python
class AttributeValue
```

A typed attribute value on a solid, a face, an edge or a vertex (`Solid.attribute_value()`, `Solid.edge_attribute()`, `Solid.with_edge_attribute()`, ...): text, a number, a point or a vector. Every value has a text form, which is what the text readers (`Solid.attribute()`, `Solid.face_attribute()`) and the STEP and 3dm writers give: text itself, a number as JSON writes it (`2.5`, `3`), a point or a vector as a JSON list (`[1,2,3]`). A point and a vector of the same numbers are different values. Immutable.

```python
AttributeValue.text(value: str) -> AttributeValue
```
A text value.

```python
AttributeValue.number(value: float) -> AttributeValue
```
A number value; it must be finite.

```python
AttributeValue.point(value: 'Point3') -> AttributeValue
```
A point value: three finite numbers.

```python
AttributeValue.vector(value: 'Point3') -> AttributeValue
```
A vector value: three finite numbers.

```python
attributeValue.kind  (attribute)
```
`"text"`, `"number"`, `"point"` or `"vector"`, in the language's own spelling.

```python
attributeValue.value  (attribute)
```
The value itself: the text, the number, or the point's or vector's three numbers. Where the language keeps them apart, the number is not-a-number (or none) unless the value is a number, and the three numbers likewise.

```python
attributeValue.form  (attribute)
```
The text form: what `Solid.attribute()` reads for the same attribute.

### TopoKind

The kinds of topology `Solid.topology_collect()` walks, coarsest first: solid (0), lump (1), shell (2), face (3), loop (4), coedge (5), edge (6), vertex (7). A loop is addressed by its face and its number among the face's loops, a coedge by those and its place along the loop; every other kind by its own number.

### RayBounce

```python
class RayBounce(NamedTuple)
```

One strike of `ray_shoot`, as a named tuple: the `point`, the `body` (an index into the solids given) and `face` struck, and the face's unit outward `normal` there.

### ProjectedPoint

```python
class ProjectedPoint(NamedTuple)
```

One hit of `project_points_to_solids` or `project_points_to_meshes`, as a named tuple: the `index` of the point projected, the `target` (an index into the bodies or meshes given), the `element` hit (the face or the triangle), the signed `t` (the hit is `point + t direction`) and the hit `point`.

### MeshSample

```python
class MeshSample(NamedTuple)
```

One point of `TriangleMesh.sample_points()`, as a named tuple: the `point` and the `triangle` it lies on.

### CurveRecognition

```python
class CurveRecognition(NamedTuple)
```

What `NurbsCurve.recognize()` found, as a named tuple: `kind` (`none`, `line`, `circle`, `arc`, `ellipse`, `elliptic_arc`); the worst `deviation` (`None` for none); the `center` (a line's start); the `x_axis` (a line's unit direction, a circle's towards the start, an ellipse's major axis); the `normal` the curve runs counter-clockwise about (zero for a line); the `radius` (a line's length, the radius, the major semi-axis) and `minor_radius` (the radius again for a circle, 0 for a line); the `angles` from `x_axis` the curve runs between; its `start` and `end`; and `plane`, the point and unit normal of the plane it lies in within the tolerance, or `None`.

### MeshClash

```python
class MeshClash(NamedTuple)
```

One clashing pair of `mesh_clash`, as a named tuple: `a` and `b` (indices into the meshes given; with `others`, `b` into those), `kind` `"penetrating"`, `"touching"` or `"too_close"`, the gap `distance` (0 when penetrating), the points `on_a` and `on_b` (the closest points; for a penetrating pair the deepest vertex inside the other mesh and its foot, else the first crossing point), the triangles `triangle_a` and `triangle_b` they lie on (`None` where a vertex stands for its mesh), the `depth` of the deepest vertex of either mesh inside the other (0 where none is, as for two bars crossing like a plus) and the number of triangle pairs `crossings` that cross.

### MeshHit

```python
class MeshHit(NamedTuple)
```

One place a line or a polyline passes through a `TriangleMesh` (`TriangleMesh.line_hits()`, `TriangleMesh.polyline_hits()`), as a named tuple: the line's parameter `t` (a polyline's: the segment index plus the fraction along it), the `triangle`, the `barycentric` weights on its corners in index order, and the `point`.

### MeshSection

```python
class MeshSection(NamedTuple)
```

One polyline of `TriangleMesh.plane_section()`, as a named tuple: the degree-1 `NurbsCurve` `curve` through its `points`, `closed` where it comes back to its start (the first point repeated last).

### HoleReport

```python
class HoleReport
```

What `Solid.hole()` did.

```python
holeReport.holes  (attribute)
```
Holes drilled, one a point.

```python
holeReport.bottoms  (attribute)
```
Per hole, the distance along the axis from the point to where the bore ends, the drill point excluded: `depth` for a blind hole; for the others the deepest point of the material it passes, rim included.

```python
holeReport.faces_added  (attribute)
```
Faces of the result on no surface of the body.

```python
holeReport.thread_depths  (attribute)
```
Per hole, a tapped thread's length from where it starts; empty without a thread.

### ThreadSize

```python
class ThreadSize
```

One row of the thread size table (`thread_sizes`, `thread_size`): ISO metric coarse M1 .. M64, ISO metric fine M8x1 .. M64x4, UNC #1 .. 1-1/2" and UNF #0 .. 1-1/2" (ASME B1.1), and the tapered pipe threads NPT 1/16 .. 2 (ASME B1.20.1) and BSPT R1/16 .. R2 (ISO 7-1). Every length in millimetres; the derived figures are the basic ISO 68-1 profile's. Frozen.

```python
threadSize.family  (attribute)
```
`"iso_metric_coarse"`, `"iso_metric_fine"`, `"unc"`, `"unf"`, `"npt"` or `"bspt"`.

```python
threadSize.designation  (attribute)
```
`"M10"`, `"M10x1.25"`, `"1/4-20 UNC"`, `"#10-32 UNF"`.

```python
threadSize.size  (attribute)
```
`"M10"`, `"1/4"`, `"#10"`.

```python
threadSize.major  (attribute)
```
The major (nominal) diameter; a pipe thread's at the small end of its gauge length.

```python
threadSize.pitch  (attribute)
```
The pitch (25.4 / TPI for a UN row).

```python
threadSize.minor  (attribute)
```
The basic minor diameter `D - 1.082532 P`: the internal thread's crest.

```python
threadSize.pitch_diameter  (attribute)
```
The basic pitch diameter `D - 0.649519 P`.

```python
threadSize.tap_drill  (attribute)
```
`D - P`: the ~75 % engagement rule, not a drill chart (M6 5.0, M10 8.5).

```python
threadSize.clearance  (attribute)
```
Clearance holes by fit, `{"fine": .., "medium": .., "coarse": ..}`: ISO 273's for a metric row, the inch chart's close, normal and loose for a UN row; empty for a pipe thread or a size with no row.

### ThreadReport

```python
class ThreadReport
```

What `Solid.thread()` did.

```python
threadReport.internal  (attribute)
```
True for a bore's thread, false for a rod's.

```python
threadReport.major  (attribute)
```
The major diameter.

```python
threadReport.minor  (attribute)
```
The basic minor diameter.

```python
threadReport.pitch  (attribute)
```
The pitch.

```python
threadReport.start  (attribute)
```
The point on the axis where the span begins.

```python
threadReport.direction  (attribute)
```
The unit direction along the axis into the span.

```python
threadReport.length  (attribute)
```
The span's length.

```python
threadReport.turns  (attribute)
```
The coil's turns, its run past an open end included.

```python
threadReport.faces_added  (attribute)
```
Faces of the result on no surface of the body.

### ThreadRecord

```python
class ThreadRecord
```

A cosmetic thread as a face carries it (`Solid.cosmetic_thread()`, or a tapped hole not modelled).

```python
threadRecord.designation  (attribute)
```
The table row's designation; `""` for an explicit form.

```python
threadRecord.major  (attribute)
```
The major diameter.

```python
threadRecord.pitch  (attribute)
```
The pitch.

```python
threadRecord.length  (attribute)
```
The span's length.

```python
threadRecord.offset  (attribute)
```
How far from the start end the span begins.

```python
threadRecord.internal  (attribute)
```
True for a bore's thread.

```python
threadRecord.left_handed  (attribute)
```
True for a left-handed thread.

```python
threadRecord.reverse  (attribute)
```
True where the span starts from the face's other end.

```python
threadRecord.starts  (attribute)
```
Threads side by side, a pitch apart: 1 for an ordinary thread.

```python
threadRecord.taper  (attribute)
```
How much the radius grows per unit along the span: 0 for a parallel thread, a pipe thread's cone otherwise.

### WrapReport

```python
class WrapReport
```

What a wrap did (`Solid.wrap_curve()`, `Solid.wrap_profiles()`, `Solid.scribe()`, `Solid.emboss_tool()`).

```python
wrapReport.kind  (attribute)
```
The map: `"exact"` (a plane, a cylinder, a cone), `"developed"` (a developable spline through unroll's grid), `"projected"` or `"best_fit"` (a face that is not developable, squished).

```python
wrapReport.deviation  (attribute)
```
The largest distance found between the refitted geometry and the true map.

```python
wrapReport.stretch  (attribute)
```
How the map stretches lengths, wrapped over flat: min, max and mean (1 where exact).

### EmbossReport

```python
class EmbossReport(WrapReport)
```

What `Solid.emboss()` did: a `WrapReport`'s fields and the faces it added.

```python
embossReport.faces_added  (attribute)
```
Faces of the result on no surface of the body.

### IndentReport

```python
class IndentReport
```

What `Solid.indent()` did.

```python
indentReport.bulges  (attribute)
```
Pieces of the wall joined on the far side.

```python
indentReport.dropped  (attribute)
```
Pieces dropped: the tool's way in.

```python
indentReport.direction  (attribute)
```
The press direction used.

### StackReport

```python
class StackReport
```

What `Solid.hole_stack()` did.

```python
stackReport.holes  (attribute)
```
Holes drilled, one a point.

```python
stackReport.faces_added  (attribute)
```
Faces of the result on no surface of the body.

```python
stackReport.exits  (attribute)
```
Per hole, the far face's distance along the axis from the point.

### HoleElement

```python
class HoleElement
```

One element of `Solid.hole_stack()`'s near or far stack. Angles in radians; a depth left out (the near stack's last element only) runs on to the far stack or the hole's end.

```python
HoleElement.bore(diameter: float, depth: 'float | None' = None) -> HoleElement
```
A straight bore `diameter` across and `depth` deep: a counterbore, a clearance or plain bore.

```python
HoleElement.countersink(diameter: float, angle: float = math.radians(90)) -> HoleElement
```
A cone of included `angle` from `diameter` down to the next element's diameter.

```python
HoleElement.taper(diameter: float, angle: float, depth: float) -> HoleElement
```
A cone from `diameter` narrowing by the half angle `angle` over `depth`.

```python
holeElement.numbers  (attribute)
```
The element's seven numbers as the C call takes them: kind, diameter, depth, angle, thread row, thread length, thread flags.

```python
HoleElement.tapped(size: 'str | ThreadSize', depth: 'float | None' = None, *, diameter=0.0, thread_length=None, left_handed=False, starts=1, modelled=True) -> HoleElement
```
A tapped bore of a thread table `size`, the tap drill unless a `diameter` is given, the thread `thread_length` long (default the element's depth); a pipe thread's size taps a tapered bore with a tapered thread. `modelled` false drills the bore alone.

### Pattern

```python
class Pattern
```

Placements for `Solid.pattern()` and `Solid.pattern_feature()`: lists of rigid `Transform`s, instance 0 the identity (the original). `skip` leaves instances out by index (Fusion's suppressed instances), 0 included. Angles are radians. A count of 0, a spacing not finite, a zero direction or axis, a skip past the count, or every instance skipped raises `BuildError`.

```python
Pattern.rectangular(direction1: Point3, count1: int, spacing1: float, direction2: 'Point3 | None' = None, count2: int = 1, spacing2: float = 0.0, symmetric: bool = False, skip: 'Iterable[int]' = ()) -> list[Transform]
```
`count1` instances `spacing1` apart along `direction1`, times `count2` `spacing2` apart along `direction2` (`None`: one row); row-major, direction 1 fastest. `symmetric` puts `count` on each side of the original along each direction (`2 count - 1`, at offsets `0, +s, -s, +2s, ...`).

```python
Pattern.circular(axis_point: Point3, axis_direction: Point3, count: int, angle: float = math.tau, symmetric: bool = False, skip: 'Iterable[int]' = ()) -> list[Transform]
```
`count` instances about the line through `axis_point` along `axis_direction`: a full turn (`angle` 2 pi, the default) spaces them evenly; less spreads them over `angle` with both ends occupied. `symmetric` spreads `count` over `angle` on each side; with a full turn, which has no sides, it raises `BuildError`. Right-handed about the direction.

```python
Pattern.along(curve: 'NurbsCurve', count: int, spacing: 'float | None' = None, orient: str = 'fixed', skip: 'Iterable[int]' = ()) -> list[Transform]
```
`count` instances along a `NurbsCurve` by arc length from its start, `spacing` apart, or spread over its whole length with both ends occupied (`spacing` `None`). `orient` `"fixed"` translates each copy; `"path"` also turns it by the curve's rotation-minimising frame from the first instance's.

```python
Pattern.mirror(plane: FrameLike) -> list[Transform]
```
Two instances: the original (the identity) and its reflection across `plane`, its z the normal, as `Transform.mirror()`. Through `Solid.pattern()` it mirrors a body (the copy turned so it stays closed and outward); through `Solid.pattern_feature()` it mirrors a feature.

### Continuity

```python
class Continuity
```

How well two faces meet along their sides — what `Solid.continuity()` returns. The angle ignores which way each face points; the curvature is the normal curvature square to the edge, about the first face's normal.

```python
continuity.gap  (attribute)
```
The largest distance between the two sides (G0).

```python
continuity.gap_at  (attribute)
```
Where on the first side it is.

```python
continuity.angle  (attribute)
```
The largest angle between the faces' normals, in radians (G1).

```python
continuity.angle_at  (attribute)
```
Where on the first side it is.

```python
continuity.curvature  (attribute)
```
The largest difference of normal curvature across the edge (G2).

```python
continuity.curvature_at  (attribute)
```
Where on the first side it is.

```python
continuity.samples  (attribute)
```
How many points along the first side were asked.

### CurveJoint

```python
class CurveJoint
```

How a curve runs across the joint to the stretch an extension added — `NurbsCurve.joint`.

```python
curveJoint.at  (attribute)
```
The parameter of the joint.

```python
curveJoint.gap  (attribute)
```
The distance between the two sides' points there.

```python
curveJoint.angle  (attribute)
```
The turn of the tangent across it, in radians.

```python
curveJoint.curvature  (attribute)
```
The jump of the curvature vector `kappa * normal` across it.

```python
curveJoint.level  (attribute)
```
The continuity reached: 0, 1 (G1) or 2 (G2).

### CurveReach

```python
class CurveReach
```

What `NurbsCurve.extend_to()` carried a curve to — `NurbsCurve.reached`.

```python
curveReach.kind  (attribute)
```
`"curve"`, `"surface"` or `"solid"`: which list it came from.

```python
curveReach.index  (attribute)
```
Its index in that list.

```python
curveReach.point  (attribute)
```
Where the extension met it.

```python
curveReach.at  (attribute)
```
The parameter of that point on the extended curve.

```python
curveReach.length  (attribute)
```
How far past the old end it is.

### KnotContinuity

```python
class KnotContinuity
```

How smoothly a curve runs through its own knots — what `NurbsCurve.knot_continuity()` returns. A curve with no inner knot, and not closed, reads zero at its start.

```python
knotContinuity.angle  (attribute)
```
The largest turn of the tangent at a knot, in radians (G1).

```python
knotContinuity.angle_parameter  (attribute)
```
The knot it is at.

```python
knotContinuity.angle_at  (attribute)
```
The point there.

```python
knotContinuity.curvature  (attribute)
```
The largest jump of the curvature vector `kappa * normal` at a knot (G2).

```python
knotContinuity.curvature_parameter  (attribute)
```
The knot it is at.

```python
knotContinuity.curvature_at  (attribute)
```
The point there.

### CurvatureTurns

```python
class CurvatureTurns
```

Where a face's curvatures change sign — what `Solid.curvature_turns()` returns. A sample within a millionth of the face's size of flat is neither sign: a cylinder's patch reads no Gaussian area.

```python
curvatureTurns.gaussian_positive  (attribute)
```
How many separate areas of the sample grid have a positive Gaussian curvature (a dome's).

```python
curvatureTurns.gaussian_negative  (attribute)
```
How many have a negative one (a saddle's).

```python
curvatureTurns.gaussian_turns  (attribute)
```
The points between opposite Gaussian signs, each an `At`: `tangent` the face's unit normal there, `parameter` its `u`.

```python
curvatureTurns.mean_positive  (attribute)
```
How many separate areas have a positive mean curvature, about the face's outward normal.

```python
curvatureTurns.mean_negative  (attribute)
```
How many have a negative one.

```python
curvatureTurns.mean_turns  (attribute)
```
The points between opposite mean signs, as `gaussian_turns`.

```python
curvatureTurns.samples  (attribute)
```
The grid's steps each way.

### HighlightKink

```python
class HighlightKink
```

The worst kink of the highlight lines crossing an edge — what `Solid.highlight_kink()` returns.

```python
highlightKink.angle  (attribute)
```
The angle in radians, 0 to pi/2, between a highlight line on one face and the same line on the other.

```python
highlightKink.at  (attribute)
```
The point along the edge it is at.

```python
highlightKink.light_point  (attribute)
```
A point on the straight light tube that shows it.

```python
highlightKink.light_direction  (attribute)
```
The tube's unit direction.

```python
highlightKink.samples  (attribute)
```
How many points along the edge were read.

### DraftPoint

```python
class DraftPoint
```

A point of a face and the draft angle there — what `Solid.draft_angle_at()` returns.

```python
draftPoint.point  (attribute)
```
The point on the face.

```python
draftPoint.uv  (attribute)
```
The surface parameters the normal was read at; none where there are none.

```python
draftPoint.normal  (attribute)
```
The face's outward unit normal there.

```python
draftPoint.angle  (attribute)
```
`asin(normal . d)` in radians, `d` the unit pull: positive where the face looks partly along the pull.

### MedialBranch

```python
class MedialBranch
```

One branch of a region's medial axis — what `Profile.medial_axis()` returns, one per branch.

```python
medialBranch.points  (attribute)
```
The points along it, end to end, each on the axis to rounding; a closed branch repeats its first point last.

```python
medialBranch.radii  (attribute)
```
Each point's distance to the boundary.

```python
medialBranch.curve  (attribute)
```
A cubic spline through the points within the tolerance (a line for two points), a one-segment open `Profile`.

```python
medialBranch.error  (attribute)
```
The largest distance from a point to the curve.

```python
medialBranch.closed  (attribute)
```
Whether the branch closes on itself (the axis of a ring).

### FaceDraft

```python
class FaceDraft
```

One face's draft over a body — what `Solid.draft_analysis()` returns, one per face. Angles in radians, areas the face's measuring mesh's.

```python
faceDraft.face  (attribute)
```
The face's index.

```python
faceDraft.min  (attribute)
```
The least draft angle over the face's samples (its triangles' centres and corners).

```python
faceDraft.max  (attribute)
```
The greatest.

```python
faceDraft.area  (attribute)
```
The face's whole area; 0 for a sliver narrower than the mesh.

```python
faceDraft.positive  (attribute)
```
The area whose angle is at least `+threshold`.

```python
faceDraft.negative  (attribute)
```
The area whose angle is at most `-threshold`.

```python
faceDraft.vertical  (attribute)
```
The area within `threshold` of 0 either way: it needs draft.

```python
faceDraft.undercut  (attribute)
```
The area whose release ray meets the body.

```python
faceDraft.kind  (attribute)
```
`"undercut"` where any area is undercut, else `"positive"`, `"negative"` or `"vertical"` where that band holds the whole face, else `"mixed"`.

### SheetRule

```python
class SheetRule
```

How a sheet-metal part is made — what every sheet verb takes. Lengths in model units, the bend's neutral layer `k_factor * thickness` past its inner face.

```python
sheetRule.thickness  (attribute)
```
The sheet's thickness, positive.

```python
sheetRule.bend_radius  (attribute)
```
The bends' inner radius; none: the thickness, 0: a hundredth of it.

```python
sheetRule.k_factor  (attribute)
```
Where the neutral layer lies, in [0, 1]; 0.44 by default.

```python
sheetRule.relief  (attribute)
```
The bend relief cut where a flange is shorter than its edge: `none`, `rectangular` (default), `round` or `tear`.

```python
sheetRule.relief_width  (attribute)
```
Its width; 0: the thickness.

```python
sheetRule.relief_depth  (attribute)
```
Its depth past the bend; 0: half the thickness.

```python
sheetRule.corner  (attribute)
```
The corner relief where two bends meet: `none`, `square`, `round` (default) or `tear`.

```python
sheetRule.corner_size  (attribute)
```
Its size; 0: twice the thickness.

```python
sheetRule.miter_gap  (attribute)
```
The gap between two flanges meeting at a corner; 0: a tenth of the thickness.

```python
sheetRule.bend_table  (attribute)
```
A `BendTable`, or none: where set, `Solid.flat_pattern()` lays each bend at the table's value instead of `k_factor`.

```python
SheetRule.gauge(table: str, gauge: str) -> SheetRule
```
The rule for a gauge of a material: `table` a built-in material (`steel`, `stainless`, `aluminium`) or a `GaugeTable`'s CSV or JSON text, `gauge` its name (`16`, `16ga`), then any other field changed. A table that does not read, or a gauge it does not list, raises `BuildError`.

### BendTable

```python
class BendTable
```

A bend table: a bend's allowance, deduction or K-factor by sheet thickness, inner radius and bend angle, as press-brake shops tabulate them, read from plain text. CSV: a header row of `thickness`, `radius`, `angle` (radians; or `angle_deg` in degrees; optional in a K-factor table) and one value column named `allowance`, `deduction` or `k_factor`, then a row per entry (commas, semicolons or tabs; `#` comments). JSON: `{"kind": "deduction", "rows": [...]}`, each row an object keyed as the columns or `[thickness, radius, angle, value]`. A lookup interpolates linearly between the rows around the bend's thickness, radius and angle; below the smallest angle listed a bend keeps that angle's K-factor; past what the table lists it raises `BuildError`. Text that does not read raises `BuildError`.

```python
```
A table from its CSV or JSON text.

```python
BendTable.from_rows(kind: str, rows: 'Iterable[tuple[float, float, float, float]]') -> BendTable
```
A table of `kind` (`allowance`, `deduction` or `k_factor`) from `(thickness, radius, angle, value)` rows, the angle in radians.

```python
bendTable.kind  (attribute)
```
What the table's values are: `allowance`, `deduction` or `k_factor`.

```python
bendTable.text  (attribute)
```
The table's text.

```python
bendTable.lookup(thickness: float, radius: float, angle: float) -> tuple[float, float, float]
```
What the table gives a bend turned `angle` at inner `radius` in sheet `thickness` thick: its allowance, deduction and K-factor.

### GaugeTable

```python
class GaugeTable
```

A material's gauge table: gauge names to sheet thicknesses, each with its bend radius and K-factor. Built in: `steel` (Manufacturers' Standard Gauge, bend radius `T`, K 0.44), `stainless` (US Standard, `T`, 0.45) and `aluminium` (Brown & Sharpe, `1.5 T`, 0.43), each gauges 3 to 30 in millimetres; or CSV (`gauge`, `thickness`, optional `bend_radius` and `k_factor`; a `# material: ...` line names it) or JSON (`{"material": ..., "gauges": [...]}`) text. One that does not read raises `BuildError`.

```python
```
A table: a built-in material's name, or CSV or JSON text.

```python
gaugeTable.table  (attribute)
```
What it was made from.

```python
gaugeTable.names  (attribute)
```
The gauges, in the table's order.

```python
gaugeTable.rule(gauge: str) -> SheetRule
```
The `SheetRule` for a gauge (`16`, `16ga` and `16 gauge` alike): its thickness, bend radius and K-factor, then any other field changed. A gauge the table does not list raises `BuildError`.

### SheetInfo

```python
class SheetInfo
```

A body read as sheet metal — what `Solid.sheet_info()` returns.

```python
sheetInfo.thickness  (attribute)
```
The sheet's thickness.

```python
sheetInfo.fixed_face  (attribute)
```
The flat broad face the reading is laid from.

```python
sheetInfo.bends  (attribute)
```
Every bend, as a `BendInfo`.

### BendInfo

```python
class BendInfo
```

One bend of a sheet body, in model space.

```python
bendInfo.a_face  (attribute)
```
The bend's face on the fixed face's side.

```python
bendInfo.b_face  (attribute)
```
Its partner across the thickness.

```python
bendInfo.radius  (attribute)
```
The inner radius.

```python
bendInfo.angle  (attribute)
```
The signed angle in radians: positive up from the fixed side.

```python
bendInfo.axis  (attribute)
```
The bend's axis: a point and a unit direction.

```python
bendInfo.line  (attribute)
```
The bend's line on the mid-thickness surface: two points.

### Weldment

```python
class Weldment
```

A frame of structure members — a profile swept along lines, in groups, its joints mitred, butted or trimmed — with the end caps, gussets and welds that go on it. Every member is a straight `Solid` of its own, rebuilt as joints change. It holds a handle of the library's, freed as Lifetimes describes.

```python
weldment.add(profile: 'Profile', lines: 'Iterable[tuple[Point3, Point3]]', anchor: str = 'centre', offset: 'Point2' = (0.0, 0.0), rotation: float = 0.0, mirror: bool = False, up: 'Point3 | None' = None, corner: str = 'miter') -> int
```
A group of members: `profile` (a `Profile.section()` or any profile) swept along each of `lines` (start and end points), the profile's `anchor` point (`origin`, `centre`, `bottom_left`, `bottom`, `bottom_right`, `left`, `right`, `top_left`, `top`, `top_right` or `centroid`) moved by `offset` laid on the line, turned `rotation` radians and mirrored about its y axis where `mirror`, its y towards `up` (none: +z). Where two members' ends meet, the group's `corner` mitres, butts or squares them (`miter`, `butt`, `square`); an end inside another member's line stops on that member's near face; three or more ends at a point butt on the earliest member. Returns the index of the group's first member. A line of no length, an up along a line, or a profile that is not one closed outline raises `BuildError`.

```python
weldment.trim(a: int, b: int, kind: str = 'butt') -> Weldment
```
The joint where members `a` and `b` meet, cut as `kind`: `miter` (the bisecting plane), `butt` (`a` runs on to `b`'s far face, `b` stops on `a`'s near face), `trim_to_member` (`b` stops on `a`, `a` left as it was) or `square`. Members that do not meet raises `BuildError`.

```python
weldment.member(i: int) -> Solid
```
Member `i`'s solid. An index out of range raises `BuildError`.

```python
weldment.info(i: int) -> Member
```
Member `i` as a `Member`: its line, frame, stock length, end cut angles, group and the members its ends stop on. An index out of range raises `BuildError`.

```python
weldment.members() -> list[Member]
```
Every member's `Member`, in order.

```python
weldment.solids() -> list[Solid]
```
Every member's solid, in order — what `cut_list` takes.

```python
weldment.end_cap(member: int, end: int, thickness: float, offset: float = 0.0, inward: bool = False) -> Solid
```
A plate of `thickness` closing member `member`'s end `end` (0 its start, 1 its end): the profile's outer outline inset `offset`, outside the end, or inside the member where `inward`. A mitred or butted end, or a thickness not positive, raises `BuildError`.

```python
weldment.gusset(a: int, b: int, leg_a: float, leg_b: float, thickness: float, chamfer: float = 0.0, offset: float = 0.0) -> Solid
```
A triangular plate of `thickness` in the corner of members `a` and `b`: legs `leg_a` along `a` and `leg_b` along `b` from their faces, its inner corner cut `chamfer` back, moved `offset` off the members' common plane. Members that do not meet in a corner, or legs not positive, raises `BuildError`.

```python
weldment.weld(a: int, b: int, size: float) -> tuple[Solid, float]
```
The fillet weld of leg `size` all round member `b`'s end where it stops on member `a` (a butt or a T joint), and its length — the bead follows the profile's outline. `b` not stopping on `a` raises `BuildError`.

```python
weldment.close() -> None
```
Free the handle now. Leaving a `with` block or the garbage collector does the same.

### Member

```python
class Member(NamedTuple)
```

One structure member of a `Weldment`, as a named tuple: what `Weldment.info()` returns. `start` and `end` are its line's points; `frame` its frame (z along the line, y the profile's up, x = y × z); `length` the stock length, from the long point of one end cut to the other's; `angles` each end cut's angle from square in radians (start, then end); `group` the group it was added in, from 0; `rests_on` the member each end stops on (start, end), `None` for a free or mitred end.

### Section

```python
class Section(NamedTuple)
```

One row of the section table, as a named tuple: what `section` returns. `designation` is the row's name as asked; `kind` one of `square_tube`, `rect_tube`, `round_tube`, `angle`, `channel` or `i_beam`; `h` the depth (a round tube's diameter); `b` the width; `t` the wall, leg or web thickness; `tf` the flange thickness (channels and I-beams, 0 otherwise); `r1` the root radius (a tube's outer corner radius) and `r2` the toe or flange-tip radius.

### JointCandidate

```python
class JointCandidate(NamedTuple)
```

A joint `infer_joints` proposes, as a record: `kind` a name `Assembly.pair()` takes (`revolute`, `cylindrical`, `pin_slot`, `spherical` or `planar`); `frame` the contact frame, twelve numbers in the coordinates the two frames placed the solids in, the pair's rest values zero; `score` in (0, 1], higher likelier; `reason` one line naming the geometry; `face_a`, `face_b`, `edge_a` and `edge_b` the faces and edge-table edges of each solid it rests on, or none.

### StructureSystem

```python
class StructureSystem
```

A structure system — SOLIDWORKS' structure system: straight members laid point to point, where two planes meet between two more, along a solid's straight edge or a sketch line, and the corner table found from where their ends meet. Each corner is a `StructureCorner` record with its trim rule — open, miter, butt with a chosen member on top, square, or an end cap. A free end starts open, two ends mitred, a T butted on the member passing through and three or more ends butted on the earliest member; every change rebuilds every member, and a corner keeps the rule set on it while that still fits. It holds a handle of the library's, freed as Lifetimes describes.

```python
structureSystem.add_points(profile: 'Profile', start: 'Point3', end: 'Point3', anchor: str = 'centre', offset: 'Point2' = (0.0, 0.0), rotation: float = 0.0, mirror: bool = False, up: 'Point3 | None' = None, tag: 'str | None' = None) -> int
```
A member from `start` to `end`: `profile` laid as `Weldment.add()` lays it — its `anchor` point moved by `offset`, turned `rotation` radians, mirrored about its y axis where `mirror`, its y towards `up` (none: +z) — tagged `tag` for the cut list. Returns the member's index. A member shorter than the tolerance, a corner too sharp for the profile or a profile that does not extrude raises `BuildError`, the system unchanged.

```python
structureSystem.add_planes(profile: 'Profile', a: 'tuple[Point3, Point3]', b: 'tuple[Point3, Point3]', start: 'tuple[Point3, Point3]', end: 'tuple[Point3, Point3]', anchor: str = 'centre', offset: 'Point2' = (0.0, 0.0), rotation: float = 0.0, mirror: bool = False, up: 'Point3 | None' = None, tag: 'str | None' = None) -> int
```
A member along the line where planes `a` and `b` meet, from where it crosses plane `start` to where it crosses plane `end`, each plane a point and a normal; laid and tagged as `StructureSystem.add_points()`. Two parallel planes, an end plane the line runs along or a zero normal raises `BuildError`.

```python
structureSystem.add_edge(profile: 'Profile', solid: 'Solid', edge: int, anchor: str = 'centre', offset: 'Point2' = (0.0, 0.0), rotation: float = 0.0, mirror: bool = False, up: 'Point3 | None' = None, tag: 'str | None' = None) -> int
```
A member along `solid`'s straight edge `edge` (an index into its edge table), start to end; laid and tagged as `StructureSystem.add_points()`. An edge past the count or not straight raises `BuildError`.

```python
structureSystem.add_sketch_line(profile: 'Profile', sketch: 'Sketch', line: int, frame: 'FrameLike', anchor: str = 'centre', offset: 'Point2' = (0.0, 0.0), rotation: float = 0.0, mirror: bool = False, up: 'Point3 | None' = None, tag: 'str | None' = None) -> int
```
A member along `sketch`'s line entity `line`, the sketch's plane laid in space by `frame` (its point `(u, v)` at `origin + u x + v y`); laid and tagged as `StructureSystem.add_points()`. An entity that is not a line raises `BuildError`.

```python
structureSystem.member(i: int) -> Solid
```
Member `i`'s solid. An index out of range raises `BuildError`.

```python
structureSystem.info(i: int) -> Member
```
Member `i` as a `Member`, as `Weldment.info()` reads a weldment's (`group` is the member's own index). An index out of range raises `BuildError`.

```python
structureSystem.members() -> list[Member]
```
Every member's `Member`, in order.

```python
structureSystem.tag(i: int) -> str
```
Member `i`'s cut-list tag, empty for none.

```python
structureSystem.source(i: int) -> str
```
How member `i`'s path was given: `points`, `planes`, `edge` or `sketch_line`.

```python
structureSystem.corner(i: int) -> StructureCorner
```
Corner `i` as a `StructureCorner`. Corners are numbered in the order first met, member by member, start then end. An index out of range raises `BuildError`.

```python
structureSystem.corners() -> list[StructureCorner]
```
The corner table: every corner's `StructureCorner`, in order.

```python
structureSystem.set_corner(i: int, rule: str, top: 'int | None' = None, thickness: float = 0.0, offset: float = 0.0, inward: bool = False) -> StructureSystem
```
Corner `i`'s `rule`: `open`, `miter`, `butt`, `square` or `end_cap`; `top` the member on top of a butt; `thickness`, `offset` and `inward` an end cap's plate, as `Weldment.end_cap()`. Rebuilds. A rule that does not fit the corner — open or an end cap on other than a free end, a miter on other than two member ends, a butt whose top is not there (or not the member through a T), a square or butt on a free end, a cap thickness not positive — raises `BuildError`, the system unchanged.

```python
structureSystem.bodies() -> list[Solid]
```
Every body: the members in order, then the end caps in corner order.

```python
structureSystem.cut_list(tolerance: 'float | None' = None) -> CutList
```
The bodies' `CutList`, as `cut_list` groups them, each member tagged with its tag and each end cap `end cap`.

```python
structureSystem.close() -> None
```
Free the handle now. Leaving a `with` block or the garbage collector does the same.

### StructureCorner

```python
class StructureCorner(NamedTuple)
```

One row of a `StructureSystem`'s corner table, as a named tuple: what `StructureSystem.corner()` returns. `point` is where the member ends meet; `members` the members there as `(member, place)` pairs in member order, `place` `start`, `end` or `through` (a member passing through, as at a T); `rule` its trim rule (`open`, `miter`, `butt`, `square` or `end_cap`); `top` the member on top of a butt (`None` otherwise); `cap` an end cap's `(thickness, offset, inward)` (`None` otherwise).

### Nest

```python
class Nest(NamedTuple)
```

A nesting's answer, as a named tuple: what `nest` returns. `placements` holds every placed copy as a `NestPlacement`, in placing order; `unplaced` the copies that fit no sheet as `(part, copy)` pairs; `sheets` how many sheets were used; `sheet_utilisation` each sheet's parts' area over its own; `utilisation` the placed parts' area over every used sheet's.

### NestPlacement

```python
class NestPlacement(NamedTuple)
```

One placed copy of a `Nest`, as a named tuple: profile `part`'s copy `copy` on sheet `sheet`, turned `angle` radians counter-clockwise, `transform` `(a, b, c, d, e, f)` taking the part's own point `(x, y)` to `(a x + b y + c, d x + e y + f)` on its sheet, the sheet's lower-left corner the origin.

### Silhouette

```python
class Silhouette(NamedTuple)
```

One chain of `TriangleMesh.silhouette()`, as a named tuple: `curve` a degree-1 curve through its `points`, `closed` where it comes back to its start (the first point repeated last).

### CutList

```python
class CutList(NamedTuple)
```

A cut list, as a named tuple: what `cut_list` returns. `groups` holds every `CutGroup`, in the order of their first bodies; `csv` the list as CSV, one line a group under the header `item,quantity,tag,length,angle1,angle2,volume,bodies` (angles in degrees, the bodies' indices joined by spaces).

### CutGroup

```python
class CutGroup(NamedTuple)
```

One line of a `CutList`, as a named tuple: bodies that are the same up to a rigid motion. `bodies` holds their indices in the list given; `tag` the first body's tag, or empty; `length` the stock length along the body's axis, long point to long point; `angles` the end cut angles from square in radians, the smaller first; `volume` one body's volume.

### FlatPattern

```python
class FlatPattern
```

A sheet body laid flat — what `Solid.flat_pattern()` returns. It holds a handle of the library's, freed as Lifetimes describes.

```python
flatPattern.body: Solid  (property)
```
The flat body: the outline extruded the thickness down from the frame.

```python
flatPattern.profile: Profile  (property)
```
The flat's outline, a `Profile` in the frame's plane.

```python
flatPattern.frame  (attribute)
```
The frame the flat lies in: the fixed face's, its top the frame's plane.

```python
flatPattern.bends  (attribute)
```
Every bend zone as drawn, a `FlatBend` each.

```python
flatPattern.fold_bends  (attribute)
```
The part's bends as `Solid.fold_flat()` takes them back, a `Bend` each.

```python
flatPattern.forms  (attribute)
```
Every formed feature's footprint on the flat — the library's tools, gussets and punches --, a `FlatForm` each.

```python
flatPattern.trim(relief: str = 'round', relief_size: float = 0.0, corner_break: str = 'none', break_size: float = 0.0, tolerance: 'float | None' = None) -> FlatPattern
```
The flat trimmed for the blank, as a new `FlatPattern`: a corner `relief` (`none`, `square`, `round` or `tear`, `relief_size` across, 0: the rule's corner size) where two bend zones end at a corner, and every convex corner between straight sides off the bend zones broken by `corner_break` (`none`, `fillet` or `chamfer`, `break_size` the radius or the leg). The bends and the forms are kept.

```python
flatPattern.formed_body(forms: 'Iterable[int] | None' = None, tolerance: 'float | None' = None) -> Solid
```
The flat blank with the formed features `forms` (indices into `FlatPattern.forms`; none: every form) left standing on it, for forms that are not flattened; `body` stays the plain blank. With none listed, gussets stay flat; a gusset crosses a bend and cannot stand on the flat, so one listed, or an index out of range, raises `BuildError`.

```python
flatPattern.dxf(units: str = 'mm', extents: bool = True, table: bool = True, labels: bool = True, notes: bool = False, dimensions: bool = False, folded: bool = False) -> str
```
The flat pattern alone as DXF R2000 text for a cutter: the outline on layer `OUTLINE`, each bend line on `BEND_UP` (green) or `BEND_DOWN` (red), centre-lined; `extents` adds the zones' edges on `BEND_EXTENT`, `table` a ruled table of the bends on `BEND_TABLE`, `labels` a label on each line (`B1 UP 90`), and, as `Page.add_flat_pattern()` draws them, `notes`, `dimensions` and `folded`.

```python
flatPattern.close() -> None
```
Free the handle now. Leaving a `with` block or the garbage collector does the same.

### FlatBend

```python
class FlatBend
```

One bend zone of a `FlatPattern`, in the flat's own plane.

```python
flatBend.centre  (attribute)
```
The zone's centre line: two points.

```python
flatBend.start  (attribute)
```
The zone's first edge: two points.

```python
flatBend.end  (attribute)
```
Its other edge: two points.

```python
flatBend.angle  (attribute)
```
The signed bend angle in radians.

```python
flatBend.radius  (attribute)
```
The inner radius.

```python
flatBend.k_factor  (attribute)
```
The neutral layer's K.

```python
flatBend.up  (attribute)
```
Whether it bends up, seen from the flat's top.

```python
flatBend.allowance  (attribute)
```
The zone's width: `|angle| (R + K T)`.

```python
flatBend.deduction  (attribute)
```
The bend deduction: twice the outside setback less the allowance.

### FlatForm

```python
class FlatForm
```

One formed feature's footprint on a `FlatPattern`, in the flat's own plane.

```python
flatForm.kind  (attribute)
```
The feature: `louvre`, `dimple`, `emboss`, `lance`, `rib`, `gusset` (across a bend zone) or `punch` (a tool body's form).

```python
flatForm.centre  (attribute)
```
The footprint's centre: x and y.

```python
flatForm.outline  (attribute)
```
The footprint's outline: its points, x and y each, closed.

```python
flatForm.lanced  (attribute)
```
Whether the tool cuts the sheet (a louvre's or a lance's slit).

### Bend

```python
class Bend
```

A bend to fold — what `Solid.fold_flat()` takes, and `FlatPattern.fold_bends` gives.

```python
bend.line  (attribute)
```
The bend's line across the flat: two points.

```python
bend.angle  (attribute)
```
The signed angle in radians: positive up.

```python
bend.radius  (attribute)
```
The inner radius.

```python
bend.k_factor  (attribute)
```
The neutral layer's K.

### Unrolled

```python
class Unrolled
```

Faces of a solid laid flat — what `Solid.unroll()` returns, read at once.

```python
unrolled.sheet  (attribute)
```
The flat faces as one open `Solid` in the xy plane.

```python
unrolled.faces  (attribute)
```
Each flat face's source face.

```python
unrolled.curves  (attribute)
```
Each curve given, as its pieces on the flat (`NurbsCurve` values).

```python
unrolled.points  (attribute)
```
Each point given at its spot on the flat; none where it lies on no face laid flat.

```python
unrolled.not_developable  (attribute)
```
The faces left out because they are not developable.

```python
unrolled.cuts  (attribute)
```
The shared edges cut, as pairs of source faces.

### FromMeshReport

```python
class FromMeshReport
```

What `Solid.from_mesh()` made of a mesh, as plain data.

```python
fromMeshReport.closed  (attribute)
```
Whether the result is a closed solid: every edge shared by two triangles, every shell orientable. Otherwise it is an open shell.

```python
fromMeshReport.faces  (attribute)
```
The result's faces.

```python
fromMeshReport.edges  (attribute)
```
The result's edges.

```python
fromMeshReport.vertices  (attribute)
```
The result's vertices, after welding.

```python
fromMeshReport.holes  (attribute)
```
Holes in the mesh: connected runs of boundary edges.

```python
fromMeshReport.boundary_edges  (attribute)
```
Triangle edges only one triangle has.

```python
fromMeshReport.non_manifold_edges  (attribute)
```
Triangle edges three or more triangles share; never repaired.

```python
fromMeshReport.flipped  (attribute)
```
Triangles whose winding the result reverses: to agree with their neighbours, or with a whole shell turned outward (or inward, for a void).

```python
fromMeshReport.dropped  (attribute)
```
Triangles dropped as degenerate after welding (a repeated corner, no area).

```python
fromMeshReport.planes  (attribute)
```
Merged plane faces: those of more than one triangle (a lone triangle's face is not counted).

```python
fromMeshReport.cylinders  (attribute)
```
Faces fitted with a cylinder (the `prismatic` mode).

```python
fromMeshReport.cones  (attribute)
```
Faces fitted with a cone (the `prismatic` mode).

```python
fromMeshReport.spheres  (attribute)
```
Faces fitted with a sphere (the `prismatic` mode).

```python
fromMeshReport.tori  (attribute)
```
Faces fitted with a torus (the `prismatic` mode).

### EquationSurfaceReport

```python
class EquationSurfaceReport
```

How a surface from formulas was fitted — what `NurbsSurface.from_equation()`, `NurbsSurface.from_height()`, `Solid.from_equation()` and `Solid.from_height()` return beside it.

```python
equationSurfaceReport.error  (attribute)
```
The largest deviation found between the surface and the formulas, at the samples and between them.

```python
equationSurfaceReport.samples  (attribute)
```
How many grid points of the formulas were evaluated.

```python
equationSurfaceReport.closed  (attribute)
```
Whether the surface closes along `u` and along `v`: its opposite sides meet.

```python
equationSurfaceReport.periodic  (attribute)
```
Whether each closed direction's seam is smooth: the surface periodic there.

```python
equationSurfaceReport.poles  (attribute)
```
Which sides collapse to a point (a sphere's ends): `u0`, `u1`, `v0`, `v1`.

### ImplicitReport

```python
class ImplicitReport
```

How an implicit field was meshed — what `TriangleMesh.from_implicit()`, `Solid.from_implicit()`, `Solid.lattice_infill_mesh()` and `Solid.lattice_infill()` return beside it.

```python
implicitReport.volume  (attribute)
```
The volume the mesh encloses.

```python
implicitReport.deviation  (attribute)
```
The largest first-order distance `|f| / |grad f|` from the mesh's vertices and triangle centres to the field's surface: a volume error is at most the mesh's area times it.

```python
implicitReport.samples  (attribute)
```
How many grid points of the field were evaluated.

```python
implicitReport.triangles  (attribute)
```
The mesh's triangles.

```python
implicitReport.closed  (attribute)
```
Whether the mesh is watertight.

### Squished

```python
class Squished
```

Faces of a solid squished flat — what `Solid.squish()` returns, read at once.

```python
squished.sheet  (attribute)
```
The flat faces as one open `Solid` in the xy plane.

```python
squished.faces  (attribute)
```
Each flat face's source face.

```python
squished.distortion  (attribute)
```
Each flat face's distortion, flat over 3D: its `area` ratio per mesh triangle and its `length` ratio per mesh edge, each as min, max and mean (weighted by the 3D area or length). A face laid exactly has lengths 1.

```python
squished.exact  (attribute)
```
The source faces laid exactly, as `Solid.unroll()` lays them.

```python
squished.curves  (attribute)
```
Each curve given, as its pieces on the flat (`NurbsCurve` values).

```python
squished.points  (attribute)
```
Each point given at its spot on the flat; none where it lies on no face squished.

### FacePoint

```python
class FacePoint
```

Where a point lies against a face — what `Solid.face_point()` and `Solid.face_inner_point()` return.

```python
facePoint.point  (attribute)
```
The nearest point of the face, inside its trims or on their boundary.

```python
facePoint.uv  (attribute)
```
That point's parameters on the face's surface.

```python
facePoint.distance  (attribute)
```
From the asked point to it.

```python
facePoint.where  (attribute)
```
Inside, on the boundary or off.

### EdgePoint

```python
class EdgePoint
```

The nearest point of an edge's curve — what `Solid.edge_point()` and `Solid.edge_inner_point()` return.

```python
edgePoint.point  (attribute)
```
The nearest point of the edge's curve over its range.

```python
edgePoint.t  (attribute)
```
The curve's parameter there.

```python
edgePoint.distance  (attribute)
```
From the asked point to it.

```python
edgePoint.on  (attribute)
```
Whether that is within the tolerance.

### EdgeConvexity

```python
class EdgeConvexity
```

How an edge's two faces meet — what `Solid.edge_convexity()` returns.

```python
edgeConvexity.kind  (attribute)
```
Smooth, convex, concave, mixed or open.

```python
edgeConvexity.angle_min  (attribute)
```
The smallest signed turn between the faces' outward normals, in radians (negative concave).

```python
edgeConvexity.angle_max  (attribute)
```
The largest (positive convex).

```python
edgeConvexity.at_min  (attribute)
```
Where the smallest is.

```python
edgeConvexity.at_max  (attribute)
```
Where the largest is.

```python
edgeConvexity.samples  (attribute)
```
The points asked along the edge (0 for an open edge or a closed surface's seam).

### Angle

```python
class Angle
```

The angle between two faces or edges — what `Solid.angle_to()` returns.

```python
angle.angle  (attribute)
```
In radians.

```python
angle.at_a  (attribute)
```
Where it is read on the first entity: its inner point, or for an axis the axis point nearest it.

```python
angle.at_b  (attribute)
```
The same on the second.

```python
angle.kind  (attribute)
```
What the two were read as: two planes, two lines, or a line and a plane.

### MinimumRadius

```python
class MinimumRadius
```

A face's smallest radius of curvature — what `Solid.face_minimum_radius()` returns.

```python
minimumRadius.radius  (attribute)
```
`1 / max(|k1|, |k2|)`; infinite for a plane.

```python
minimumRadius.curvature  (attribute)
```
That principal curvature, signed about the face's outward normal: positive where the face bends away from it (a boss), negative toward it (a bore).

```python
minimumRadius.at  (attribute)
```
Where.

```python
minimumRadius.uv  (attribute)
```
Its parameters on the face's surface.

```python
minimumRadius.direction  (attribute)
```
The curvature's unit principal direction.

```python
minimumRadius.samples  (attribute)
```
The grid stations read inside the trims (0 where a closed form answered).

### FaceCurvature

```python
class FaceCurvature
```

A face's bending at one point — what `Solid.face_curvature_at()` returns. The curvatures are signed about the face's outward normal: positive where the face bends away from it (a ball's outside).

```python
faceCurvature.point  (attribute)
```
The face's point: the foot of the point asked.

```python
faceCurvature.uv  (attribute)
```
Its parameters on the face's surface.

```python
faceCurvature.normal  (attribute)
```
The face's outward unit normal there.

```python
faceCurvature.max  (attribute)
```
The larger principal curvature, 1/length.

```python
faceCurvature.min  (attribute)
```
The smaller principal curvature.

```python
faceCurvature.max_direction  (attribute)
```
The larger curvature's unit direction.

```python
faceCurvature.min_direction  (attribute)
```
The smaller curvature's unit direction.

```python
faceCurvature.gaussian  (attribute)
```
`max * min`, 1/length^2.

```python
faceCurvature.mean  (attribute)
```
`(max + min) / 2`.

### ValueRange

```python
class ValueRange
```

The least and greatest of one figure over a face, and where each is — in a `FaceCurvatureMap` and a `FaceSlope`.

```python
valueRange.min  (attribute)
```
The least.

```python
valueRange.max  (attribute)
```
The greatest.

```python
valueRange.min_at  (attribute)
```
Where the least is.

```python
valueRange.max_at  (attribute)
```
Where the greatest is.

### FaceCurvatureMap

```python
class FaceCurvatureMap
```

A face's curvature over all of it — what `Solid.face_curvature_map()` returns.

```python
faceCurvatureMap.samples  (attribute)
```
How many grid samples inside the face's trims were read.

```python
faceCurvatureMap.gaussian  (attribute)
```
The Gaussian curvature's `ValueRange`.

```python
faceCurvatureMap.mean  (attribute)
```
The mean curvature's `ValueRange`.

```python
faceCurvatureMap.max  (attribute)
```
The larger principal curvature's `ValueRange`.

```python
faceCurvatureMap.min  (attribute)
```
The smaller principal curvature's `ValueRange`.

```python
faceCurvatureMap.radius  (attribute)
```
The smallest radius of curvature, `1 / max(|max|, |min|)`; infinite for a flat face.

```python
faceCurvatureMap.radius_at  (attribute)
```
Where it is.

### FaceSlope

```python
class FaceSlope
```

A face's slope against a direction — what `Solid.face_slope()` returns.

```python
faceSlope.samples  (attribute)
```
How many grid samples were read.

```python
faceSlope.angle  (attribute)
```
The `ValueRange` of the angle, in radians (0 to pi), between the outward normal and the direction.

### FaceDeviation

```python
class FaceDeviation
```

How far points or another face stand off a face — what `Solid.points_deviation()` and `Solid.faces_deviation()` return. Each distance is to the nearest point of the trimmed face, signed by its outward normal (positive outside).

```python
faceDeviation.count  (attribute)
```
How many points were measured.

```python
faceDeviation.within  (attribute)
```
How many lie within the tolerance.

```python
faceDeviation.max  (attribute)
```
The largest distance.

```python
faceDeviation.max_at  (attribute)
```
The point measured there.

```python
faceDeviation.mean  (attribute)
```
The mean distance.

```python
faceDeviation.rms  (attribute)
```
The root-mean-square distance.

```python
faceDeviation.low  (attribute)
```
The most negative signed distance.

```python
faceDeviation.high  (attribute)
```
The most positive signed distance.

```python
faceDeviation.angle  (attribute)
```
Between two faces, the largest angle (radians) between their outward normals; 0 for points.

```python
faceDeviation.angle_at  (attribute)
```
Where that angle is.

### EdgeTangentPlane

```python
class EdgeTangentPlane
```

A face's tangent plane at a point of one of its edges — what `Solid.face_tangent_plane_at_edge()` returns.

```python
edgeTangentPlane.point  (attribute)
```
The edge's point.

```python
edgeTangentPlane.normal  (attribute)
```
The face's outward unit normal there.

```python
edgeTangentPlane.tangent  (attribute)
```
The edge's unit tangent, the way its curve runs.

```python
edgeTangentPlane.inward  (attribute)
```
The unit direction in the plane, square to the edge, into the face.

### GearProfile

```python
class GearProfile
```

A gear's profile and its report — what `Profile.gear_involute()`, `Profile.gear_wheel_cycloidal()` and `Profile.gear_pinion_cycloidal()` return. Frozen.

```python
gearProfile.profile  (attribute)
```
The gear's closed outline, a `Profile`.

```python
gearProfile.pitch_radius  (attribute)
```
The pitch radius, `module teeth / 2`.

```python
gearProfile.base_radius  (attribute)
```
The involute's base circle, `pitch_radius cos(pressure_angle)`; `None` for cycloidal gearing.

```python
gearProfile.tip_radius  (attribute)
```
The largest radius on the profile.

```python
gearProfile.root_radius  (attribute)
```
The smallest radius on the profile.

```python
gearProfile.thickness  (attribute)
```
The tooth (leaf) thickness on the pitch circle, as an arc length.

```python
gearProfile.undercut  (attribute)
```
Involute only: whether the gear's cutter would undercut it. The undercut is not drawn: the flank starts on the base or root circle.

### Naca

```python
class Naca
```

A NACA 4- or 5-digit airfoil by its numbers, fractions of the chord, built exactly from the textbook formulas (Abbott & von Doenhoff): `Naca.parse()` a code (`"0012"`, `"2412"`, `"23012"`, `"23112"`), or `Naca.four()` and `Naca.five()` by value — a 4.5 % camber is `four(0.045, 0.4, 0.12)`. The thickness is laid off normal to the camber line. The leading edge is at the origin, the chord along +x, the upper surface toward +y, and every curve runs from the upper trailing edge round the leading edge to the lower one. `closed_te` (the default) closes the trailing edge on one point `(chord, 0)`; open, it gapes `0.021 thickness chord`. Frozen.

```python
naca.series  (attribute)
```
4 or 5.

```python
naca.camber  (attribute)
naca.lift  (attribute)
```
A 4-digit section's maximum `camber` and a 5-digit one's design `lift` coefficient (`0.15 L`); the other is 0.

```python
naca.position  (attribute)
```
Where the camber peaks along the chord; 0.05 to 0.25 by 0.05 on a 5-digit section.

```python
naca.thickness  (attribute)
```
The largest thickness.

```python
naca.reflex  (attribute)
```
A 5-digit section's reflexed camber line (the third digit 1); false otherwise.

```python
Naca.parse(code: str) -> Naca
```
The airfoil a 4- or 5-digit code names. A code that is not 4 or 5 digits, a 5-digit position outside 1 to 5, a third digit not 0 or 1, reflex at position 1, a thickness outside (0, 40 %] or camber with no position raises `BuildError` (`naca_parse: ...`).

```python
Naca.four(camber: float, position: float, thickness: float) -> Naca
```
A 4-digit section: maximum `camber` at `position`, `thickness`.

```python
Naca.five(lift: float, position: float, thickness: float, reflex: bool = False) -> Naca
```
A 5-digit section: design `lift` coefficient, maximum camber at `position`, `thickness`, the camber line `reflex`ed or not.

```python
naca.points(chord: float, count: int = 101, closed_te: bool = True) -> list[tuple[float, float]]
```
`count` (odd, 7 to 100 000; 101 by default) exact points at `chord`, cosine-spaced on each surface, from the upper trailing edge to the leading edge (the middle point, `(0, 0)`) and on to the lower trailing edge. A chord not positive, a count even or out of range, or numbers out of range raises `BuildError` (`naca_points: ...`).

```python
naca.spline(chord: float, controls: int = 32, closed_te: bool = True) -> tuple[list[tuple[float, float]], float]
```
The `controls` (8 to 200; 32 by default) control points of an open clamped cubic on uniform knots — the spline a page editor without knots of its own draws, as `curve.naca` does — from the upper trailing edge round to the lower, least-squares fitted to cosine-spaced exact points, and its error: the largest distance from 2 001 exact points to the curve. Refuses as `Naca.points()` does, or for `controls` out of range (`naca_spline: ...`).

```python
naca.profile(chord: float, closed_te: bool = True, tolerance: 'float | None' = None) -> tuple[Profile, float]
```
A closed `Profile` at `chord` and the largest distance found between it and the airfoil: one cubic NURBS within `tolerance` (`None`: `1e-5 chord`) from the upper trailing edge round to the lower, and a line closing an open trailing edge. Refuses as `Naca.points()` does, for a tolerance not positive, or for a fit that misses the tolerance, saying by how much (`profile_naca: ...`).

### Settle

```python
class Settle
```

Where the follower came to rest — what `contact_settle` returns. Frozen.

```python
settle.value  (attribute)
```
The follower's resting angle, in radians; never penetrating.

```python
settle.contact  (attribute)
```
Where it touches the driver, a `SettleContact`; `None` where it stopped at the limit.

```python
settle.recoiled  (attribute)
```
Whether it started penetrating and was pushed back against the direction.

```python
settle.steps  (attribute)
```
The gap evaluations spent.

### SettleContact

```python
class SettleContact
```

Where a `Settle` touches. Frozen.

```python
settleContact.point  (attribute)
```
The midpoint of the closest pair, in the common plane.

```python
settleContact.normal  (attribute)
```
The unit contact normal, from the driver toward the follower.

```python
settleContact.driver  (attribute)
```
The driver's touching `(loop, segment)`: loop 0 the outer, 1.. the holes in order; the segment an index into that loop's.

```python
settleContact.follower  (attribute)
```
The follower's touching `(loop, segment)`.

### AreaProperties

```python
class AreaProperties
```

A profile's area properties in its own plane — what `Profile.area_properties()` returns.

```python
areaProperties.area  (attribute)
```
The region's area: the outer loop less its holes.

```python
areaProperties.area_error  (attribute)
```
The integration's bound on it.

```python
areaProperties.perimeter  (attribute)
```
Every loop's length, holes included.

```python
areaProperties.centroid  (attribute)
```
In the profile's coordinates.

```python
areaProperties.centroid_error  (attribute)
```
The bound on it.

```python
areaProperties.second_moments  (attribute)
```
`(Ixx, Iyy, Ixy)` about the centroid: `Ixx` about the axis parallel to x, `Ixy` the product itself, not negated (unlike a solid's inertia).

```python
areaProperties.moments_error  (attribute)
```
The bound on them.

```python
areaProperties.principal_moments  (attribute)
```
Ascending.

```python
areaProperties.principal_axes  (attribute)
```
Their two unit axes, the second the first turned a right angle.

```python
areaProperties.accuracy_met  (attribute)
```
Whether every bound is within the accuracy asked.

### Deviation

```python
class Deviation(NamedTuple)
```

How far apart two profiles' outlines run, as a named tuple: what `Profile.deviation()` returns. `max_distance` is the largest distance from a point of either outline to the other, reached between `max_a` on the profile asked and `max_b` on the other; `min_distance` the smallest (0 where they meet), between `min_a` and `min_b`. Points are (x, y); every figure within the tolerance asked of the true one.

### Polygon

```python
class Polygon(NamedTuple)
```

A regular polygon added to a sketch, as `Sketch.add_polygon_at()` returns it: plain data. `centre` is the centre point's id, `circumcircle` and `incircle` the two construction circles', `corners` the corner points' ids and `sides` the side lines' ids (side `k` runs corner `k` to corner `k + 1`); `feature` is its feature id (`Sketch.feature()`).

### Chamfer

```python
class Chamfer(NamedTuple)
```

What `Sketch.chamfer()` and `Sketch.chamfer_angle()` added, as plain data: `line` the new line's id, `points` the ids of its two ends (on `a`, then on `b`), `corner` the old corner point, kept as the virtual sharp, and `dimensions` the two driving dimensions (along `a`, then along `b` or the angle).

### SketchFillet

```python
class SketchFillet(NamedTuple)
```

What `Sketch.fillet()` added, as plain data: `arc` the new arc's id, `points` the ids of its two tangent points (on `a`, then on `b`), `centre` the arc's centre point, `corner` the old corner point, kept as the virtual sharp, `tangents` the two tangent constraints holding the arc at its joints (to `a`, then to `b`) and `radius` the driving radius dimension.

### SketchPattern

```python
class SketchPattern(NamedTuple)
```

What `Sketch.pattern_rectangular()` and `Sketch.pattern_circular()` added, as plain data: `copies` one list of entity ids per copy (the source excluded, each in the order of the source entities; rectangular copies row by row, the first direction fastest), `steps` the construction lines of a circular pattern (two, none for a rectangular one) and `dimensions` the driving dimensions (rectangular: the first step's horizontal and vertical distances, then the second's where it is used; circular: the step angle); `feature` is its feature id (`Sketch.feature()`).

### SketchMirror

```python
class SketchMirror(NamedTuple)
```

What `Sketch.mirror()` added, as plain data: `copies` one entity id per source entity, in their order (for a point on the line, the point itself), and `constraints` the constraints holding the copies to their sources (symmetric about the line, equal radius for circles and arcs, point on line for a shared point).

### SketchSlot

```python
class SketchSlot(NamedTuple)
```

What `Sketch.add_slot_at()`, `Sketch.add_slot_centre_at()` and `Sketch.add_slot_overall_at()` made, as plain data: `centres` the two arc centre points, `centreline` the construction line between them, `arcs` the two half-circle caps (about centre 0, then centre 1), `sides` the two sides (side 0 on the centreline's right, from centre 0 toward centre 1) and `points` a centre slot's middle point or an overall slot's two tips (empty for a centre-to-centre slot).

### SketchArcSlot

```python
class SketchArcSlot(NamedTuple)
```

What `Sketch.add_arc_slot_at()` and `Sketch.add_arc_slot_through_at()` made, as plain data: `centre` the centreline arc's centre point, `ends` its start and end points (the caps' centres), `centreline` the construction centreline arc, `outer` and `inner` the arcs about `centre`, and `caps` the half-circle caps at the start, then the end.

### SketchTangentCircle

```python
class SketchTangentCircle(NamedTuple)
```

What `Sketch.add_circle_two_tangents()` and `Sketch.add_circle_three_tangents()` made, as plain data: `centre` the circle's centre point, `circle` the circle, `tangents` the tangent constraints holding it (one per curve, in order) and `radius` the driving radius dimension of a two-tangent circle (`None` for three).

### SketchOffset

```python
class SketchOffset(NamedTuple)
```

What `Sketch.offset()` made, as plain data: `copies` one list per side (one, or two for a two-sided offset, the positive side first), each holding the copy of every source curve in the order given; `connectors` the construction lines holding an open chain's copied ends square to the source; `dimensions` the offset dimensions, the first named `offsetN` and driving, every other one reading it.

### PatchReport

```python
class PatchReport
```

How well an N-sided patch meets — `Solid.patch_report`, measured with `Solid.continuity()` on every neighbour and every spoke.

```python
patchReport.faces  (attribute)
```
How many faces: one per side of the hole.

```python
patchReport.boundary  (attribute)
```
The worst `Continuity` against the neighbours: the gap over every side, the angle over those met at G1 or G2, the curvature over those met at G2.

```python
patchReport.internal  (attribute)
```
The worst `Continuity` across the patch's own spokes.

```python
patchReport.corner_angle  (attribute)
```
The largest angle, in radians, between a boundary's tangent at a corner of the hole and the neighbour before it's tangent plane: what no patch can meet there, 0 where the neighbours meet each other at G1.

```python
patchReport.guides  (attribute)
```
The largest distance from the guide curves (sampled densely) and points to the patch (`Solid.n_sided_patch_guided()`); 0 with none.

### Curvature

```python
class Curvature
```

A curve's bending at a parameter — what `NurbsCurve.curvature()` returns.

```python
curvature.kappa  (attribute)
```
The curvature, 1 / radius; 0 on a straight piece.

```python
curvature.tangent  (attribute)
```
The unit tangent, along increasing parameter.

```python
curvature.normal  (attribute)
```
The unit normal toward the centre of curvature; zero on a straight piece.

```python
curvature.binormal  (attribute)
```
`tangent x normal`; zero on a straight piece.

```python
curvature.centre  (attribute)
```
The centre of the osculating circle, or `None` on a straight piece.

### At

```python
class At
```

A point at arc length — what `Solid.edge_point_at_length()` and `Profile.point_at_length()` return, and each sample of the divides — beside an estimate of how far its arc length can be trusted.

```python
at.point  (attribute)
```
The point.

```python
at.tangent  (attribute)
```
The unit tangent there, along the edge or loop; zero where the curve stops.

```python
at.parameter  (attribute)
```
The curve's own parameter at the point: on an edge, its curve's (a circle's angle, a line's fraction); on a profile, its side's (a line's 0 to 1, an arc's angle about its centre — a clockwise arc's decreasing along it — a spline's parameter).

```python
at.segment  (attribute)
```
On a profile, the side the point lies on: its segment's index, or the segment count for the implicit closing side. Empty on an edge (`None` in Python, `CADACLYSM_BLACKSMITH_NONE` in C).

```python
at.error  (attribute)
```
An estimate of how far the true arc length to the point is from the `s` asked for: the length's error up to it plus the inversion's own residual.

```python
at.from_polyline  (attribute)
```
The curve was a sampled polyline: exact for its points and not for whatever they were sampled from.

### Classifier

```python
class Classifier
```

A closed solid meshed once and asked where point after point lies: what `Solid.classifier()` returns. It keeps its own reference to the body. Calls on one classifier take turns (a lock inside the library), so build one per thread to classify in parallel.

```python
classifier.contains(point: Point3) -> str
```
Where `point` is: inside, outside, or on within the tolerance of the boundary. A point not finite raises `BuildError`.

```python
classifier.close() -> None
```
Free the handle. Leaving a `with` block or the garbage collector does the same.

### Projector

```python
class Projector
```

A solid meshed once and asked for its nearest point to point after point: what `Solid.projector()` returns. It keeps the mesh, its search tree and each face's trim judge between queries, and its own reference to the body. Calls on one projector take turns (a lock inside the library), so build one per thread to ask in parallel.

```python
projector.closest_point(p: Point3, max_distance: 'float | None' = None) -> PointFoot | None
```
The nearest point of the body's boundary to `p`, as a `PointFoot`, or `None` beyond `max_distance` — `Solid.closest_point()`'s answer, at the projector's tolerance. A point not finite or a negative `max_distance` raises `BuildError`.

```python
projector.curve_closest_points(curve: 'NurbsCurve', max_distance: 'float | None' = None) -> CurveBodyFoot | None
```
The nearest points of `curve` and the body's boundary, as a `CurveBodyFoot`, or `None` beyond `max_distance` — `Solid.curve_closest_points()`'s answer, at the projector's tolerance. The projector's lock is held for the whole curve query: other threads asking this projector, for points or curves, wait for it. A negative `max_distance` or a curve too long for the tolerance raises `BuildError`.

```python
projector.close() -> None
```
Free the handle. Leaving a `with` block or the garbage collector does the same.

### PointFoot

```python
class PointFoot(NamedTuple)
```

The nearest point of a solid, or of one face, to a query point, as a named tuple: what `Solid.closest_point()`, `Projector.closest_point()` and `Solid.face_closest_point()` return. `point` lies on the boundary and `distance` is from the query point to it. What the point lies on is named as `Closest` names each side: `kind` is `"face"`, `"edge"` or `"vertex"`, `index` the kernel's id for it, and `edge` the index `Solid.edge_rows` uses for an edge foot — what `Solid.edge_length()`, `Solid.fillet()` and `Solid.edge_closest_point()` take, so read `edge`, not `index`, for the public edge number — none for a face, a vertex, and an edge the fillet table does not hold. `uv` is the face parameter of a foot inside a face, none for an edge or a vertex foot. `normal` is unit: a face foot's outward normal; an edge or vertex foot's direction from the foot to the query point; on the body (`distance` 0) the mean of the adjacent faces' outward normals. `refined` is `True` when the foot was refined onto the exact geometry: `distance` is then never below the true minimum and within the tolerance of it; `False` is the mesh's answer, within `[d - 2/3 tolerance, d + tolerance]` of the true minimum `d`.

### SmallSolidsHealed

```python
class SmallSolidsHealed(NamedTuple)
```

What `Solid.heal_small_solids()` did, as a named tuple: `solid` the healed solid, and how many small solids it `removed`, `merged` into a neighbour and `kept`.

### RestrictReport

```python
class RestrictReport(NamedTuple)
```

What `Solid.restrict_bsplines()` did, as a named tuple: the `tolerance` used, how many NURBS `surfaces` and edge `curves` it refitted, the furthest a refit moved (`max_deviation`), and how many were outside a cap and `refused` — left as they were, no fit within the caps coming within the tolerance.

### CurvePair

```python
class CurvePair(NamedTuple)
```

The nearest points of two curves, as a named tuple: what `NurbsCurve.closest_points()` returns, and a `NearestObject`'s answer for a curve. `point_a` lies on the curve asked at its parameter `t_a`, `point_b` on the other at `t_b`, `distance` apart (0 where they cross). Exact.

### CurveBodyFoot

```python
class CurveBodyFoot(NamedTuple)
```

The nearest points of a curve and a solid's boundary, as a named tuple: what `Solid.curve_closest_points()` and `Projector.curve_closest_points()` return, and a `NearestObject`'s answer for a solid or a projector. `point_on_curve` lies on the curve at its parameter `t`, `point_on_body` on the boundary, `distance` apart. `crossing` is `True` where the curve passes through the boundary: `distance` is then exactly 0 and the earliest crossing in `t` answers. The body's side is the point query's foot at `point_on_curve`, named as `PointFoot` names it: `kind`, `index` the kernel's id, and `edge` the index `Solid.edge_rows` uses for an edge foot (read `edge`, not `index`, for the public edge number; none otherwise), `uv` none off a face, `normal` unit. `refined` `False` is the mesh's answer, within `[d - 2/3 tolerance, d + tolerance]` of the true minimum `d`.

### NearestObject

```python
class NearestObject(NamedTuple)
```

The nearest of a list of things to a curve, as a named tuple: what `NurbsCurve.closest_object()` returns. `which` is the item's index in the list, `distance` from `point_on_curve` (at the curve's parameter `t`) to `point_on_item`. `answer` is the item's own answer: a `CurveBodyFoot` for a solid or a projector, a `CurvePair` (side `a` the curve asked) for a curve, a `CurveMeshFoot` for a `TriangleMesh`, a `CurveSurfaceFoot` for a `NurbsSurface`, none for a point.

### TriangleMesh

```python
class TriangleMesh
```

A triangle mesh and its search tree, built once and immutable: nearest points and nearest points to a curve are answered **exactly** against it — no tolerance, no `refined` figure. `TriangleMesh(positions, indices)` takes the vertices and the triangles (three vertex indices each, any winding), each as a sequence of triples, one flat sequence, or an array; both are copied. A zero-area triangle is accepted and answers as its longest edge. `Solid.triangle_mesh()` gives a solid's own. No triangles, an index past the vertex count, or a coordinate that is not finite raises `BuildError`. Nothing in it changes after it is built, so calls on one mesh from several threads at once are safe and do not take turns. Close it when done, or let the language's scope do it; see Lifetimes.

```python
TriangleMesh.from_implicit(f: str, bounds, voxel: float, params: 'dict[str, float] | None' = None, max_voxels: 'int | None' = None) -> tuple[TriangleMesh, ImplicitReport]
```
The implicit field `f(x, y, z)` — inside where it is negative — over the box `bounds` (its two corners), meshed watertight by dual contouring at `voxel`, beside an `ImplicitReport`. The field is cut by the box, so what reaches a side closes on it; creases and corners (an `smax`, a box's) stay sharp, each vertex placed where the field's planes meet in its cell.

`f` is a formula in the expression language `NurbsCurve.from_equation()` reads, over `x`, `y`, `z` and `params`, with the fields `gyroid(x, y, z, cell)`, `schwarz_p(...)` and `diamond(...)` (one period every `cell`), the blends `smin(a, b, k)` and `smax(a, b, k)`, and `metaballs(x, y, z, centres, radii)`. A sphere: `sqrt(x^2 + y^2 + z^2) - 10`; a gyroid sheet: `abs(gyroid(x, y, z, 10)) - 0.4`. A coarse voxel is a fast preview. A formula that does not parse or fails, a voxel that is not a positive length, an empty box, a grid over `max_voxels` (by default 256 cubed) or a field inside nowhere raises `BuildError`.

```python
triangleMesh.vertex_count: int  (property)
```
How many vertices the mesh holds.

```python
triangleMesh.triangle_count: int  (property)
```
How many triangles the mesh holds.

```python
triangleMesh.checksum() -> int
```
The mesh's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its positions, then its triangles, the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. An unsigned 64-bit integer where the language has one; Java's `long` and Godot's `int` hold the same bits, Node a `BigInt`. Compare across languages as 16 hex digits.

```python
triangleMesh.memory_estimate() -> int
```
About how many bytes the mesh holds (Rhino's `MemoryEstimate`): positions, triangles and its search tree.

```python
triangleMesh.bounds: tuple[tuple[float, float, float], tuple[float, float, float]]  (property)
```
The box of every vertex, as `(min, max)`.

```python
triangleMesh.measure() -> MeshMeasure
```
The mesh's `MeshMeasure`: the triangles' total area, the volume they enclose (signed by the winding: positive for a closed mesh wound outward, meaningful only for a closed one) and that volume's centroid — the area's, where the volume is zero to rounding.

```python
triangleMesh.closest_point(p: Point3, max_distance: 'float | None' = None) -> MeshPoint | None
```
The nearest point of the mesh to `p`, as a `MeshPoint` — exact, the lower triangle where several share the point — or `None` where it lies beyond `max_distance` (none, NaN or infinite: no limit; a point on the mesh is within 0). A point not finite or a negative `max_distance` raises `BuildError`.

```python
triangleMesh.curve_closest_points(curve: 'NurbsCurve', max_distance: 'float | None' = None) -> CurveMeshFoot | None
```
The nearest points of `curve` and the mesh, as a `CurveMeshFoot`, or `None` where the mesh lies farther than `max_distance` (none, NaN or infinite: no limit). Exact. Where the curve passes through a triangle the answer is a `crossing`, `distance` exactly 0, at the earliest crossing in `t`; among equal distances the lower triangle, then the lower `t`, answers. A mesh has no inside: a curve within a closed mesh answers its distance to the triangles. A curve that is not valid or a negative `max_distance` raises `BuildError`.

```python
triangleMesh.line_hits(origin: Point3, direction: Point3, t0: float = 0.0, t1: float = math.inf) -> list[MeshHit]
```
Where the line `origin + t direction`, `t` in `[t0, t1]`, passes through the mesh's triangles, in increasing `t`, one `MeshHit` each: the default range is a ray (Rhino's `Intersection.MeshRay`, Fusion's `MeshBody.calculateCollisionsWithRay`), `(0, 1)` the segment to `origin + direction` (`MeshLine`), `(-inf, inf)` a whole line. Exact per triangle; a line in a triangle's plane does not hit it; one hit where triangles share an edge or a vertex, the lowest triangle's. A direction with no length or `t1 < t0` raises `BuildError`.

```python
triangleMesh.sample_points(count: int, seed: int = 0) -> list[MeshSample]
```
`count` points spread at random over the triangles, each triangle getting its share by area (Onshape's `evMeshPoints`), one `MeshSample` each; the same `seed` (0 to 2^32 - 1, 0 by default) gives the same points on every platform. A mesh with no area raises `BuildError`.

```python
triangleMesh.polyline_hits(points: 'Iterable[Point3]') -> list[MeshHit]
```
Where the polyline through `points` passes through the mesh (Rhino's `Intersection.MeshPolyline`), in order along it, one `MeshHit` each with `t` the segment index plus the fraction along it. Fewer than two points raises `BuildError`.

```python
triangleMesh.plane_section(origin: Point3, normal: Point3) -> list[MeshSection]
```
The mesh cut by the plane through `origin` with `normal` (Rhino's `Intersection.MeshPlane`): polylines, one `MeshSection` each, `closed` where they come back to their start. A triangle lying in the plane gives its region's outline, an edge touching the plane from one side nothing. A normal of zero length raises `BuildError`.

```python
triangleMesh.contains(point: Point3, tolerance: 'float | None' = None) -> str
```
Where `point` lies against the mesh (Rhino's `Mesh.IsPointInside`): `"on"` within `tolerance` of a triangle (`None`: to rounding), else `"inside"` where the mesh's winding number about it is more than one half (inside a closed, outward-facing mesh), else `"outside"`. A point not finite raises `BuildError`.

```python
triangleMesh.positions: list[tuple[float, float, float]]  (property)
```
The mesh's vertices, in index order, as `(x, y, z)` points.

```python
triangleMesh.indices: list[tuple[int, int, int]]  (property)
```
The mesh's triangles, in order, as three vertex indices each, the winding kept.

```python
triangleMesh.file(format: str = 'stl', name: 'str | None' = None) -> bytes
```
The mesh as one file's bytes in `format`, any `mesh_file` writes: `"stl"` (binary, the default), `"stl-ascii"`, `"obj"`, `"glb"`, `"gltf"`, `"3mf"` (in millimetres), `"ply"` or `"ply-ascii"` — the mesh the file's one body, object or node, uncoloured (a light grey in a glTF), each vertex with its triangles' area-weighted normal where the format stores one. `name` is the body's (left out or empty: `Mesh`). An unknown format raises `BuildError`.

```python
triangleMesh.check() -> MeshCheck
```
The mesh's defects as a `MeshCheck` (Rhino's `Mesh.Check`), counted on its own vertex indices — nothing is welded first, so an unwelded STL mesh reads every edge a boundary.

```python
triangleMesh.repaired(weld_tolerance: 'float | None' = None) -> tuple[TriangleMesh, MeshRepairReport]
```
This mesh repaired, a new `TriangleMesh`, with a `MeshRepairReport` of what changed (Rhino's `Weld`, `CullDegenerateFaces`, `CullUnusedVertices` and `UnifyNormals`; Fusion's mesh repair "rebuild"): points within `weld_tolerance` welded (transitively; `None`, 0 or NaN: a millionth of the box diagonal), degenerate and duplicate triangles and unused vertices dropped, each edge-connected piece oriented consistently (a non-orientable one left as it was) and each closed one pointed outward, a void inside another inward. Non-manifold edges are kept. A negative or infinite `weld_tolerance`, or a mesh left with no triangle, raises `BuildError`.

```python
triangleMesh.holes_filled(max_edges: int = 0) -> tuple[TriangleMesh, int]
```
This mesh with each boundary loop of at most `max_edges` edges (0: every loop) closed by a fair patch, a new `TriangleMesh`, with the number of loops filled (Rhino's `FillHoles`, Fusion's mesh repair "close holes"). Each patch is the loop's minimum-weight triangulation (a loop of more than 160 edges is fanned to its centroid), refined to the length of the edges round the hole and faired so it continues the surface's slope across its rim; it walks its rim edges against the mesh, so an oriented mesh stays oriented. Weld an STL mesh first (`TriangleMesh.repaired()`): unwelded, every triangle is a hole.

```python
triangleMesh.smoothed(iterations: int = 1, factor: float = 0.5, method: str = 'taubin', keep_boundary: bool = True) -> TriangleMesh
```
This mesh smoothed, a new `TriangleMesh` (Rhino's `Mesh.Smooth`, Fusion's mesh smooth): `iterations` passes of `method` — `"laplacian"` (each point moves `factor` of the way to its edge neighbours' mean; shrinks) or `"taubin"` (a Laplacian pass, then one back; does not shrink) — `factor` in (0, 1]. With `keep_boundary` the points on a boundary edge stay put; otherwise they move along the boundary only. Points on a non-manifold edge always stay. Another method or a factor outside (0, 1] raises `BuildError`.

```python
triangleMesh.shelled(thickness: float, direction: str = 'inside') -> TriangleMesh
```
This mesh made a wall `thickness` thick, a new `TriangleMesh` (Fusion's mesh shell; Rhino's `Mesh.Offset` with solidify): the mesh and its offset along the triangles' normals, `direction` `"inside"` (the mesh the outer face), `"outside"` (the mesh the inner face) or `"both"` (half each way). Each vertex moves so its triangles' planes move by the offset, so a box's walls come out exactly `thickness` thick, corners included; an open mesh's rims are joined to their offsets by a wall, so a sheet comes back closed. Orient the mesh first (`TriangleMesh.repaired()`); where the thickness exceeds the local radius of curvature the offset crosses itself (`TriangleMesh.self_intersections()` finds it). Another direction or a thickness not positive and finite raises `BuildError`.

```python
triangleMesh.self_intersections() -> list[MeshCrossing]
```
Every pair of this mesh's triangles that cross or overlap, ascending, as `MeshCrossing`s (Rhino's `Mesh.GetSelfIntersections`); empty where none do. Triangles sharing a vertex count only where they cross away from it, two sharing an edge only where they fold onto each other; a crossing no larger than a billionth of the mesh's size is not one.

```python
triangleMesh.silhouette(direction: 'Point3 | None' = None, eye: 'Point3 | None' = None, boundary: bool = True, plane: 'tuple[Point3, Point3] | None' = None) -> list[Silhouette]
```
This mesh's silhouette — Fusion's `MeshBody.silhouette` — seen along `direction` (a parallel view) or from the point `eye` (a perspective view), as `Silhouette`s: every edge between a triangle facing the view and one facing away (a triangle seen edge on, or of no area, faces away) and, with `boundary`, every rim edge of an open mesh, chained into polylines through each vertex where exactly two such edges meet. Vertices at the same position count as one. With `plane` (a point and a normal) every point is projected onto it along the view, or from the eye. A zero direction, a zero plane normal, a view direction lying in the plane, an eye on the plane, or a point whose ray runs parallel to the plane or away from it raises `BuildError`; a mesh with no silhouette gives none.

```python
TriangleMesh.box(min: Point3, max: Point3, divisions: 'tuple[int, int, int]' = (1, 1, 1)) -> TriangleMesh
```
A closed box from `min` to `max`, a new `TriangleMesh` (Rhino's `Mesh.CreateFromBox`), each face a grid of `divisions` (x, y, z; each 1 to 1024) cells, two triangles a cell, facing outward. A corner that is not finite, `min` not below `max` on every axis or a division out of range raises `BuildError`.

```python
TriangleMesh.plane(origin: Point3, x_axis: Point3, y_axis: Point3, divisions: 'tuple[int, int]' = (1, 1)) -> TriangleMesh
```
An open grid of `divisions` (each 1 to 1024) cells over `origin + s x_axis + t y_axis`, `s` and `t` in 0..1, a new `TriangleMesh` facing `x_axis × y_axis` (Rhino's `Mesh.CreateFromPlane`). Axes zero or parallel, or a division out of range, raises `BuildError`.

```python
TriangleMesh.sphere(centre: Point3, radius: float, segments: int = 32, rings: int = 16) -> TriangleMesh
```
A UV sphere, a new `TriangleMesh` (Rhino's `Mesh.CreateFromSphere`): `segments` (3 to 4096) round the z axis, `rings` (2 to 4096) from pole to pole, each pole one vertex. A radius not positive and finite or a count out of range raises `BuildError`.

```python
TriangleMesh.ico_sphere(centre: Point3, radius: float, subdivisions: int = 3) -> TriangleMesh
```
An icosphere, a new `TriangleMesh` (Rhino's `Mesh.CreateIcoSphere`): an icosahedron split in four `subdivisions` times (0 to 7), the new points on the sphere — `20 × 4^n` triangles.

```python
TriangleMesh.quad_sphere(centre: Point3, radius: float, subdivisions: int = 8) -> TriangleMesh
```
A quad sphere, a new `TriangleMesh` (Rhino's `Mesh.CreateQuadSphere`): a cube of `subdivisions` squared cells a face (1 to 256), spaced at equal angles and pushed onto the sphere, two triangles a cell — `12 × n²` triangles.

```python
TriangleMesh.cylinder(base: Point3, top: Point3, radius: float, segments: int = 32, caps: bool = True) -> TriangleMesh
```
A cylinder from `base` to `top`, a new `TriangleMesh` (Rhino's `Mesh.CreateFromCylinder`), `segments` (3 to 4096) round, closed by a fan at each end where `caps`, else an open tube.

```python
TriangleMesh.cone(base: Point3, apex: Point3, radius: float, segments: int = 32, cap: bool = True) -> TriangleMesh
```
A cone from the circle of `radius` round `base` to `apex`, a new `TriangleMesh` (Rhino's `Mesh.CreateFromCone`), `segments` (3 to 4096) round, its base closed by a fan where `cap`.

```python
TriangleMesh.torus(centre: Point3, axis: Point3, major: float, minor: float, segments: int = 48, tube_segments: int = 24) -> TriangleMesh
```
A torus round `axis` through `centre`, a new `TriangleMesh` (Rhino's `Mesh.CreateFromTorus`): a core circle of radius `major`, `segments` round it, and a tube of radius `minor` (below `major`), `tube_segments` round (each 3 to 4096).

```python
TriangleMesh.from_polylines(outline: 'Iterable[Point3]', holes: 'Iterable[Iterable[Point3]]' = ()) -> TriangleMesh
```
The planar region inside the closed polyline `outline`, less its `holes`, a new `TriangleMesh` (Rhino's `Mesh.CreateFromClosedPolyline` and `CreateFromTessellation`): a constrained Delaunay triangulation in the outline's best-fit plane, every edge kept and no point added, facing the way the outline winds. A repeated closing point is dropped. A loop of fewer than three distinct points, loops crossing or touching, a hole outside the outline or points off the plane raises `BuildError`.

```python
TriangleMesh.pipe(curve: 'NurbsCurve', radius: float, segments: int = 16, tolerance: 'float | None' = None, caps: bool = True) -> TriangleMesh
```
A tube of `radius` along a `NurbsCurve`, a new `TriangleMesh` (Rhino's `Mesh.CreateFromCurvePipe`): rings of `segments` (3 to 4096) points on rotation-minimising frames, at stations where the curve sags no more than `tolerance` (`None` or 0: a thousandth of its box diagonal) from its chords. A closed curve gives a tube closed on itself; an open one is capped where `caps`.

```python
TriangleMesh.extrusion(curve: 'NurbsCurve', direction: Point3, tolerance: 'float | None' = None) -> TriangleMesh
```
The open strip a `NurbsCurve` sweeps moved by `direction`, a new `TriangleMesh` (Rhino's `Mesh.CreateFromCurveExtrusion`), at the pipe's stations, facing tangent × direction; a closed curve gives a band.

```python
triangleMesh.union(other: 'TriangleMesh') -> TriangleMesh
```
Everything inside this mesh or `other`, a new closed `TriangleMesh` (Rhino's `Mesh.CreateBooleanUnion`). Both are cut along each other by corefinement and the pieces chosen by winding number; a face the two share in one plane is kept once. Either mesh not closed raises `BuildError` (fill or heal it first).

```python
triangleMesh.difference(other: 'TriangleMesh') -> TriangleMesh
```
Everything inside this mesh and outside `other`, a new closed `TriangleMesh` (Rhino's `Mesh.CreateBooleanDifference`). Either mesh not closed, or an empty result, raises `BuildError`.

```python
triangleMesh.intersection(other: 'TriangleMesh') -> TriangleMesh
```
Everything inside both meshes, a new closed `TriangleMesh` (Rhino's `Mesh.CreateBooleanIntersection`). Either mesh not closed, or an empty result (meshes apart), raises `BuildError`.

```python
triangleMesh.split(other: 'TriangleMesh') -> tuple[TriangleMesh | None, TriangleMesh | None]
```
This mesh split by `other` (Rhino's `Mesh.CreateBooleanSplit`): the part outside it and the part inside it, each closed by `other`'s surface, `None` where a part is empty. Either mesh not closed raises `BuildError`.

```python
triangleMesh.subdivided(levels: int = 1, smooth: bool = True) -> TriangleMesh
```
This mesh subdivided `levels` times (1 to 6), each triangle into four, a new `TriangleMesh`: Loop subdivision where `smooth` (Rhino's `CreateRefinedLoopMesh`), else flat midpoints (`Subdivide`); a rim stays a curve.

```python
triangleMesh.reduced(target_triangles: int) -> TriangleMesh
```
This mesh reduced to at most `target_triangles` by quadric edge collapse, a new `TriangleMesh` (Rhino's `Mesh.Reduce`). A target of 0 raises `BuildError`.

```python
triangleMesh.collapsed_short_edges(min_length: float) -> tuple[TriangleMesh, int]
```
This mesh with every edge shorter than `min_length` collapsed, a new `TriangleMesh`, and the number of collapses (Rhino's `CollapseFacesByEdgeLength`); a collapse that would make it non-manifold or turn a triangle over is skipped.

```python
triangleMesh.offset(distance: float) -> TriangleMesh
```
The lone offset surface `distance` along the vertex normals (negative against them), a new `TriangleMesh` with the same triangles (Rhino's `Mesh.Offset` without solidify; with it, see `TriangleMesh.shelled()`). A distance of 0 raises `BuildError`.

```python
triangleMesh.topology_vertices() -> list[tuple[float, float, float]]
```
The mesh's topological vertices: mesh vertices at exactly one position are one, so a mesh whose corners are repeated per triangle still reads as one connected surface. Each a point. The topology is worked out afresh on every call.

```python
triangleMesh.topology_vertex_of() -> list[int]
```
The topological vertex of each mesh vertex, in mesh-vertex order: an index into `TriangleMesh.topology_vertices()`.

```python
triangleMesh.topology_edges() -> list[tuple[int, int, int]]
```
The topological edges — each pair of topological vertices a triangle side joins — in the order first met, each as its two topological vertices (lower first) and how many triangles meet along it: 1 naked, 2 manifold, more non-manifold.

```python
triangleMesh.edge_triangles(edge: int) -> list[int]
```
The triangles round topological edge `edge` (an index into `TriangleMesh.topology_edges()`), ascending. An edge out of range raises `BuildError`.

```python
triangleMesh.naked_edges() -> list[int]
```
The naked topological edges — one triangle each — ascending. A closed mesh has none.

```python
triangleMesh.disjoint_count() -> int
```
How many disjoint pieces the mesh is: its triangles grouped where they share a topological vertex.

```python
triangleMesh.naked_edges_healed(distance: float) -> tuple[TriangleMesh, int]
```
This mesh with naked edges within `distance` of each other welded or split onto each other, a new `TriangleMesh`, and the number of naked edges closed (Rhino's `HealNakedEdges`, `MatchEdges`).

```python
triangleMesh.unwelded(angle: float = 0.0) -> TriangleMesh
```
This mesh unwelded, a new `TriangleMesh` (Rhino's `Mesh.Unweld`): an edge stays shared only where its two triangles' normals are less than `angle` radians (0 to π) apart, so 0 gives every triangle its own corners. Triangle order is kept.

```python
triangleMesh.point_at(triangle: int, barycentric: Point3) -> tuple[float, float, float]
```
The point at `barycentric` (three weights, divided by their sum) on `triangle` (Rhino's `Mesh.PointAt`). A triangle past the last raises `BuildError`.

```python
triangleMesh.normal_at(triangle: int, barycentric: Point3) -> tuple[float, float, float]
```
The unit normal at `barycentric` on `triangle` (Rhino's `Mesh.NormalAt`): the angle-weighted vertex normals blended by the weights. A triangle past the last raises `BuildError`.

```python
triangleMesh.unwrapped(max_angle: 'float | None' = None) -> MeshUnwrap
```
This mesh unwrapped, as a `MeshUnwrap` (Rhino's `MeshUnwrapper`, LSCM): charts grown while their triangles' normals stay within `max_angle` radians (`None` or 0: 60 degrees) of the chart's, cut until each is a disk, flattened by least-squares conformal maps at their true area and packed without overlap in the unit square. Topology is by vertex index: weld an STL mesh first (`TriangleMesh.repaired()`). A negative angle or one over π raises `BuildError`.

```python
triangleMesh.projected_uvs(projection: 'str | int' = 'planar', origin: 'Point3' = (0.0, 0.0, 0.0), z_axis: 'Point3' = (0.0, 0.0, 1.0), x_axis: 'Point3' = (1.0, 0.0, 0.0), size: 'Point3' = (1.0, 1.0, 1.0)) -> list[tuple[tuple[float, float], ...]]
```
Texture coordinates by projection (Rhino's plane, box, cylinder and sphere `TextureMapping`s applied by `Mesh.SetTextureCoordinates`): three (u, v) pairs a triangle, its corners in index order — the layout `TriangleMesh.unwrapped()` gives and `TriangleMesh.vertex_colours()` samples. The frame is `origin`, its `z_axis` and its `x_axis` (made square to z; y = z × x), and `size` how far along the frame's x, y and z one texture repeat reaches. `planar` reads `(x / sx, y / sy)`; `box` puts each triangle on the face its normal points most along, read from outside and upright; `cylindrical` reads the angle about z from x in turns and `z / sz`; `spherical` the same angle and the latitude from the −z pole (0) to the +z pole (1). A triangle across the cylinder's or sphere's seam keeps its coordinates together. Another projection, a degenerate frame or a size it uses not positive raises `BuildError`.

```python
triangleMesh.vertex_colours(image: 'bytes | FilePath', uvs, filter: str = 'bilinear', wrap: str = 'repeat', v_origin: str = 'bottom') -> list[tuple[float, float, float, float]]
```
A colour per vertex, RGBA in 0..1, sampled from `image` (a PNG or JPEG file's bytes) at `uvs` (Rhino's `Mesh.CreateVertexColorsFromBitmap`): three coordinates a triangle, as `TriangleMesh.projected_uvs()` and `TriangleMesh.unwrapped()` give them — each vertex then takes the mean of its corners' samples — or one a vertex. The image covers 0..1 with texel centres at (i + 0.5) / n, read `bilinear` (the default) or `nearest`, `repeat`ing (the default) or `clamp`ed outside it; `v_origin` `bottom` (the default: v = 0 is the image's bottom row, as in Rhino and OpenGL) or `top` (glTF). The image's values are taken as stored. An image that does not decode, a coordinate count neither way or a coordinate not finite raises `BuildError`.

```python
triangleMesh.coloured_file(colours, format: str = 'ply', name: 'str | None' = None) -> bytes
```
`TriangleMesh.file()` with a colour per vertex (as `TriangleMesh.vertex_colours()` gives), written by the formats that carry one: PLY and OBJ per vertex, glTF as `COLOR_0` under a white material, 3MF as a colour group; STL is written uncoloured. A colour count that is not one a vertex raises `BuildError`.

```python
triangleMesh.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### MeshMeasure

```python
class MeshMeasure(NamedTuple)
```

A bare mesh's measures, what `TriangleMesh.measure()` returns: the triangles' total `area`, the `volume` they enclose (signed by their winding; meaningful for a closed mesh) and that volume's `centroid` — the triangles' area centroid where the volume is zero to rounding.

### MeshPoint

```python
class MeshPoint
```

The nearest point of a `TriangleMesh` to a query point: what `TriangleMesh.closest_point()` returns. Exact.

```python
meshPoint.point  (attribute)
```
The point on the mesh.

```python
meshPoint.distance  (attribute)
```
The distance from the query point to `point`.

```python
meshPoint.triangle  (attribute)
```
The lowest-numbered triangle holding the point: on an edge or a vertex several triangles share, the lower triangle answers.

```python
meshPoint.barycentric  (attribute)
```
The point's three weights on `triangle`'s corners, in index order, summing to 1.

```python
meshPoint.kind  (attribute)
```
What the point lies on: `"face"` (inside `triangle`), `"edge"` or `"vertex"`.

```python
meshPoint.vertices  (attribute)
```
What `kind` names: an edge's two vertex indices ascending, a vertex's one, none for a face.

### CurveMeshFoot

```python
class CurveMeshFoot
```

The nearest points of a curve and a `TriangleMesh`: what `TriangleMesh.curve_closest_points()` returns, and a `NearestObject`'s answer for a mesh. Exact. The mesh's side is named as `MeshPoint` names it, flat.

```python
curveMeshFoot.distance  (attribute)
```
The distance from `point_on_curve` to `point_on_mesh`.

```python
curveMeshFoot.t  (attribute)
```
The curve's parameter at `point_on_curve`.

```python
curveMeshFoot.point_on_curve  (attribute)
```
The point on the curve.

```python
curveMeshFoot.point_on_mesh  (attribute)
```
The point on the mesh.

```python
curveMeshFoot.triangle  (attribute)
```
The lowest-numbered triangle holding `point_on_mesh`.

```python
curveMeshFoot.barycentric  (attribute)
```
`point_on_mesh`'s three weights on `triangle`'s corners, in index order, summing to 1.

```python
curveMeshFoot.kind  (attribute)
```
What `point_on_mesh` lies on: `"face"`, `"edge"` or `"vertex"`.

```python
curveMeshFoot.vertices  (attribute)
```
What `kind` names: an edge's two vertex indices ascending, a vertex's one, none for a face.

```python
curveMeshFoot.crossing  (attribute)
```
`True` where the curve passes through a triangle: `distance` is then exactly 0, at the earliest crossing in `t`. A curve that touches without passing through is distance 0 and `False`.

### MeshCheck

```python
class MeshCheck
```

A `TriangleMesh`'s defects: what `TriangleMesh.check()` returns (Rhino's `Mesh.Check`), counted on the mesh's own vertex indices — nothing is welded first.

```python
meshCheck.vertices  (attribute)
```
How many vertices the mesh holds.

```python
meshCheck.triangles  (attribute)
```
How many triangles the mesh holds.

```python
meshCheck.unused_vertices  (attribute)
```
How many vertices no triangle uses.

```python
meshCheck.degenerate_triangles  (attribute)
```
How many triangles repeat a vertex or have no area.

```python
meshCheck.duplicate_triangles  (attribute)
```
How many triangles use the same three vertices as an earlier one.

```python
meshCheck.boundary_edges  (attribute)
```
How many edges have one triangle.

```python
meshCheck.boundary_loops  (attribute)
```
How many loops the boundary edges chain into: the holes.

```python
meshCheck.non_manifold_edges  (attribute)
```
How many edges have three triangles or more.

```python
meshCheck.disoriented_edges  (attribute)
```
How many edges have two triangles walking them the same way.

```python
meshCheck.components  (attribute)
```
How many edge-connected pieces the mesh is.

```python
meshCheck.closed  (attribute)
```
`True` where the mesh has no boundary, non-manifold, degenerate or duplicate triangle or edge, and is `oriented`.

```python
meshCheck.oriented  (attribute)
```
`True` where no edge is disoriented.

### MeshRepairReport

```python
class MeshRepairReport
```

What `TriangleMesh.repaired()` did, counted.

```python
meshRepairReport.welded_vertices  (attribute)
```
How many vertices were merged into another.

```python
meshRepairReport.unused_vertices  (attribute)
```
How many vertices no triangle used were dropped.

```python
meshRepairReport.degenerate_triangles  (attribute)
```
How many degenerate triangles were dropped.

```python
meshRepairReport.duplicate_triangles  (attribute)
```
How many duplicate triangles were dropped.

```python
meshRepairReport.flipped_triangles  (attribute)
```
How many triangles were turned over, to agree with their neighbours or to point a closed piece outward (a void inward).

### MeshCrossing

```python
class MeshCrossing
```

Two triangles of one `TriangleMesh` that cross or overlap: what `TriangleMesh.self_intersections()` lists (Rhino's `Mesh.GetSelfIntersections`).

```python
meshCrossing.a  (attribute)
```
The lower triangle's index.

```python
meshCrossing.b  (attribute)
```
The higher triangle's index: `a < b`.

```python
meshCrossing.overlap  (attribute)
```
`True` where the two overlap in one plane, `False` where they cross.

```python
meshCrossing.p  (attribute)
```
One end of the crossing segment, or for an overlap one of two far-apart points of it.

```python
meshCrossing.q  (attribute)
```
The segment's other end, or the overlap's other far-apart point.

### MeshUnwrap

```python
class MeshUnwrap
```

A `TriangleMesh` unwrapped: what `TriangleMesh.unwrapped()` returns (Rhino's `MeshUnwrapper`). A vertex has one uv within its chart.

```python
meshUnwrap.uvs  (attribute)
```
Each triangle's three corner `(u, v)`s in the unit square, in triangle and corner order.

```python
meshUnwrap.charts  (attribute)
```
Each triangle's chart, numbered from 0 in order of first triangle.

```python
meshUnwrap.chart_count  (attribute)
```
How many charts.

### NurbsSurface

```python
class NurbsSurface
```

An untrimmed NURBS surface, immutable: nearest points and nearest points to a curve are answered **exactly** against it — no tolerance, no `refined` figure. `NurbsSurface(points, counts, degree_u, degree_v, weights, knots_u, knots_v)` takes the control net of `counts = (n_u, n_v)` points, rows along `u` (point `i * n_v + j` is row `i`, column `j`), as a sequence of triples, one flat sequence, or an array; degrees 1 to 7 (3 by default); `weights` one per point, positive and finite, or none for a plain B-spline; and the full clamped knot vectors (`n + degree + 1` values each, non-decreasing, the first and the last `degree + 1` equal), or none for clamped and uniform over [0, 1]. Everything is copied. `Solid.face_surface()` gives a face's own. A degree out of range, too few points for a degree, a point that is not finite, a bad weight, or knots of the wrong count, decreasing or not clamped raises `BuildError`. Its Bézier patches are cut once, at the first query, and kept; nothing else in it changes, so calls on one surface from several threads at once are safe. Close it when done, or let the language's scope do it; see Lifetimes.

```python
nurbsSurface.degree_u: int  (property)
```
The degree along `u`.

```python
nurbsSurface.degree_v: int  (property)
```
The degree along `v`.

```python
nurbsSurface.counts: tuple[int, int]  (property)
```
The control net's size, `(n_u, n_v)`.

```python
nurbsSurface.domain: tuple[tuple[float, float], tuple[float, float]]  (property)
```
The parameter domain, `((u0, u1), (v0, v1))`.

```python
nurbsSurface.checksum() -> int
```
The surface's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its degrees, control counts, control net, weights and knots, the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. An unsigned 64-bit integer where the language has one; Java's `long` and Godot's `int` hold the same bits, Node a `BigInt`. Compare across languages as 16 hex digits.

```python
nurbsSurface.memory_estimate() -> int
```
About how many bytes the surface holds (Rhino's `MemoryEstimate`): its control net, weights and knots, and its kept Bezier patches once a closest-point query has cut them.

```python
nurbsSurface.point_at(u: float, v: float) -> tuple[float, float, float]
```
The point at `(u, v)`. A parameter outside the domain or not finite raises `BuildError`.

```python
nurbsSurface.normal_at(u: float, v: float) -> tuple[float, float, float]
```
The unit normal at `(u, v)` (`dS/du x dS/dv`, normalised). A parameter outside the domain or not finite, or a place where the partials are parallel (a pole — exactly where a `SurfacePoint`'s `normal` is zero), raises `BuildError`.

```python
nurbsSurface.to_sheet() -> Solid
```
The whole surface as an open one-face sheet `Solid`. The sheet's face is this surface reparametrised over [0, 1] x [0, 1]: its `Solid.face_surface()` has that domain, not this one's. A surface of no size raises `BuildError`.

```python
nurbsSurface.closest_point(p: Point3, max_distance: 'float | None' = None) -> SurfacePoint | None
```
The nearest point of the surface to `p`, as a `SurfacePoint` — exact, the lower `u`, then the lower `v`, among equal distances — or `None` where it lies beyond `max_distance` (none, NaN or infinite: no limit; a point on the surface is within 0). A point not finite or a negative `max_distance` raises `BuildError`.

```python
nurbsSurface.curve_closest_points(curve: 'NurbsCurve', max_distance: 'float | None' = None) -> CurveSurfaceFoot | None
```
The nearest points of `curve` and the surface, as a `CurveSurfaceFoot`, or `None` where the surface lies farther than `max_distance` (none, NaN or infinite: no limit). Exact. Where the curve passes through the surface the answer is a `crossing`, `distance` exactly 0, at the earliest crossing in `t`; among equal distances the lower `u`, then `v`, then `t`, answers. A curve that is not valid or a negative `max_distance` raises `BuildError`.

```python
nurbsSurface.intersect(other: 'NurbsSurface', tolerance: 'float | None' = None, progress: Progress = None, *, cancel=None) -> Intersection
```
Where this untrimmed surface and `other` meet (Rhino's `Intersection.SurfaceSurface`): each as its one-face sheet (`NurbsSurface.to_sheet()`), intersected as `Solid.intersect()` intersects two bodies, as an `Intersection` (every chain's faces 0). A body against a surface is `Solid.intersect()` with the surface's sheet. `tolerance` `None` is the effective tolerance.

```python
nurbsSurface.control_points() -> list[tuple[float, float, float]]
```
The control net, `n_u * n_v` points, row `i` (along `u`) point `j` at `i * n_v + j` — the order the constructor takes them in.

```python
nurbsSurface.weights() -> list[float]
```
The weights, one per control point in the net's order (all 1 for a plain B-spline).

```python
nurbsSurface.knots(direction: str) -> list[float]
```
The full knot vector along `direction` (`"u"` or `"v"`): `n + degree + 1` values. Another direction raises `BuildError`.

```python
nurbsSurface.elevate(direction: str, by: int = 1) -> NurbsSurface
```
The same surface, exactly, raised `by` degrees (1 by default) along `direction` (to at most 12; Rhino's `IncreaseDegreeU/V`).

```python
nurbsSurface.insert_knot(direction: str, t: float, times: int = 1) -> NurbsSurface
```
The same surface, exactly, with the knot `t` (strictly inside the domain) inserted `times` times along `direction`: more control points, every point kept. A `t` outside the domain, a `times` of 0, or a multiplicity past the degree, raises `BuildError`.

```python
nurbsSurface.refine_knots(direction: str, knots: 'Iterable[float]') -> NurbsSurface
```
The same surface, exactly, with every knot of `knots` (non-decreasing, each strictly inside the domain, no multiplicity past the degree) inserted along `direction`.

```python
nurbsSurface.remove_knot(direction: str, t: float, times: int = 1, tolerance: 'float | None' = None) -> tuple[NurbsSurface, int]
```
Up to `times` copies of the inner knot `t` along `direction` removed, each only while every row of the net stays within `tolerance` (an absolute length; none, 0 or NaN: the net's effective tolerance) of itself: the surface and how many went — 0, and an unchanged copy, where none could. A `t` that is not an inner knot, or a negative tolerance, raises `BuildError`.

```python
nurbsSurface.extend(side: str, length: float) -> NurbsSurface
```
The surface continued `length` past `side` (`"u_start"`, `"u_end"`, `"v_start"` or `"v_end"`; Rhino's `Surface.Extend`) along its own end polynomials — curvature-continuous, every old `(u, v)` keeping its point, the domain grown on that side. Another side, or a length that is not positive and finite, raises `BuildError`.

```python
nurbsSurface.merge(other: 'NurbsSurface', tolerance: 'float | None' = 1e-06) -> NurbsSurface
```
This surface and `other` joined along a side they share into one surface, as Rhino's MergeSurfaces: a side of each, any of the four either way along, must be the same curve within `tolerance` (1e-6 by default; `None` or 0: the two nets' effective tolerance); `other` is turned to continue this one across it, this one keeping its parameters and the shared row of control points. Every point of either is a point of the result; knots at the joint are removed as far as it allows, so two halves of one smooth surface come back as that surface. A side collapsed to a point (a pole) is never the shared side. No side shared, sides that meet only in part, or a shared side parametrised differently raises `BuildError`.

```python
nurbsSurface.tween(other: 'NurbsSurface', count: int, method: str = 'matching', samples: 'int | None' = None, align: bool = False, tolerance: 'float | None' = None) -> list[NurbsSurface]
```
`count` surfaces evenly between this surface and `other`, surface `i` at the fraction `(i + 1) / (count + 1)`, as Rhino's CreateTweenSurfaces. `method` is how: `"matching"` (the default) reparametrises both to `[0, 1]` each way, makes them compatible exactly (degrees elevated, knots merged) and blends their homogeneous nets; `"plain"` blends the nets as they stand and refuses nets that differ in degree, count or knots; `"sampling"` (Rhino's CreateTweenSurfacesWithSampling) takes `samples` points each way, evenly in parameter, blends them and interpolates a cubic surface through them, of any two structures; `"arc_length"` does the same with the samples evenly spaced by length. A direction closed in both gives a periodic tween there. `samples` is required by `"sampling"` and `"arc_length"` (at least 3 along an open direction, 4 along a closed one) and refused by the others. With `align`, `other` is first lined up with this surface, as `lined_up_with` does, so the tweens do not twist; off (the default), `u` goes with `u` and `v` with `v`, as given. `tolerance` (None: the nets' effective tolerance) decides whether a direction is closed. A `count` of 0 or too few samples raises `BuildError`.

```python
nurbsSurface.lined_up_with(other: 'NurbsSurface', tolerance: 'float | None' = None) -> tuple[NurbsSurface, int]
```
This surface turned to lie the way `other` does, as `tween`'s `align` turns it: of the eight orientations (`u` and `v` swapped or not, each direction reversed or not) the one whose four corners and two mid-iso curves lie nearest `other`'s, and along a direction both close in, its seam moved to line up too — the same point set either way. Answers the surface and its orientation: 1 `u` reversed, 2 `v` reversed, 4 swapped (applied before the reversals), added together; 0 as given, when the surface comes back unchanged. `tolerance` (None: the nets' effective tolerance) decides whether a direction is closed.

```python
nurbsSurface.offset(distance: float, tolerance: 'float | None' = None) -> NurbsSurface
```
This surface moved `distance` along its normal, as Rhino's Surface.Offset, over the same domain: its point at `(u, v)` within `tolerance` (none: the effective tolerance) of this one's point there moved `distance` along the normal. A plane offsets exactly (`fit_error` 0); any other surface is refitted, `fit_error` bounding the distance from the exact offset. The result holds the offset's values, not a reference back to this surface. A distance that is not finite, a surface with no normal somewhere, or an offset that folds over (a curvature radius used up) raises `BuildError`.

```python
nurbsSurface.reduce_degree(direction: str, degree: int, tolerance: 'float | None' = None) -> NurbsSurface
```
This surface lowered to `degree` along `direction` (`"u"` or `"v"`) within `tolerance` (`None`: the effective tolerance), as OCCT's BSplSLib degree reduction: a non-rational surface over the same domain, the other direction's degree, knots and parameters untouched. Each row of the net that way is fitted at the lower degree over one shared knot vector, a span split wherever any row misses; `fit_error` is the worst row's deviation, which bounds the distance between the two surfaces at equal `(u, v)`. A degree of 0 or not below the surface's that way, a rational surface (weights not all equal), or a tolerance no fit reaches raises `BuildError`.

```python
NurbsSurface.rail_revolve(profile: 'NurbsCurve', rail: 'NurbsCurve', axis, scale_height: bool = False) -> NurbsSurface
```
`profile` revolved once about `axis` (a point and a direction) while `rail` scales it, as Rhino's rail revolve: at each angle the profile is scaled about the axis so that its end nearer the rail rides on the rail — a tube round an elliptical rail swells and narrows with it. With `scale_height` its heights along the axis scale the same way. Exact: the tensor product of the two curves, no fit. An axis with no direction, a reference end on the axis, or (with `scale_height`) one at the axis's own height raises `BuildError`.

```python
nurbsSurface.fit_error  (attribute)
```
On a surface from `NurbsSurface.offset()`, the largest distance found between it and the exact offset; on one from `NurbsSurface.from_equation()` or `NurbsSurface.from_height()`, the fit's largest deviation from the formulas; `None` on any other.

```python
nurbsSurface.second_derivatives(u: float, v: float) -> tuple[tuple[float, float, float], ...]
```
The point and its partial derivatives to second order at `(u, v)`: `(S, Su, Sv, Suu, Suv, Svv)` (Rhino's `Surface.Evaluate` to order 2). A parameter outside the domain or not finite raises `BuildError`.

```python
nurbsSurface.curvature(u: float, v: float) -> SurfaceCurvature
```
The principal, Gaussian and mean curvatures and the principal directions at `(u, v)`, as a `SurfaceCurvature` (Rhino's `Surface.CurvatureAt`). A parameter outside the domain or not finite, or a pole (no normal), raises `BuildError`.

```python
nurbsSurface.third_derivatives(u: float, v: float) -> tuple[tuple[float, float, float], ...]
```
The point and its partial derivatives to third order at `(u, v)`: `(S, Su, Sv, Suu, Suv, Svv, Suuu, Suuv, Suvv, Svvv)` (Fusion's `SurfaceEvaluator` third derivatives); the first six are `NurbsSurface.second_derivatives()`'. A parameter outside the domain or not finite raises `BuildError`.

```python
nurbsSurface.curvature_derivative(u: float, v: float, direction: Point3) -> CurvatureDerivative
```
How the principal, Gaussian and mean curvatures change at `(u, v)` along `direction` (any vector not along the normal), as a `CurvatureDerivative` (Onshape's `evFaceCurvatureDerivative`), exactly, from the third derivatives. A parameter outside the domain or not finite, a pole (no normal), or a direction zero, not finite or along the normal raises `BuildError`.

```python
NurbsSurface.from_equation(x: str, y: str = '0', z: str = '0', u: 'tuple[float, float]' = (0.0, 1.0), v: 'tuple[float, float]' = (0.0, 1.0), params: 'dict[str, float] | None' = None, tolerance: 'float | None' = 0.001, degree: int = 3, closed: 'bool | None | tuple[bool | None, bool | None]' = None, max_points: 'int | None' = None, frame=None, vars: 'tuple[str, str]' = ('u', 'v')) -> tuple[NurbsSurface, EquationSurfaceReport]
```
The surface of the formulas `x`, `y`, `z` (`y` and `z` `"0"` by default) over `u` = (`u0`, `u1`) and `v` = (`v0`, `v1`), beside an `EquationSurfaceReport`: NX's body by equation as a sheet. Sampled on a grid that refines itself where the fit misses, interpolated in the formulas' own parameters — its domain is the rectangle, and its point at `(u, v)` lies within the report's error of the formulas' point there — and checked against the formulas between the samples too.

The formulas are text in the expression language `NurbsCurve.from_equation()` reads — its functions, units and dimension checks, **angles in radians** — so they cross every binding unchanged. `params` names the other numbers the formulas read; the variables are `u` and `v` unless renamed. A torus: `(R + r*cos(v))*cos(u)`, `(R + r*cos(v))*sin(u)`, `r*sin(v)` over `u` and `v` from 0 to `2*pi`.

`tolerance` 1e-3 by default; `degree` 1 to 7 each way (3; the next odd degree where a direction is periodic); `closed` (each way) `None` closes a direction where its opposite sides meet within the tolerance — periodic where the seam is smooth — `False` never, `True` always; `max_points` (250000) caps the grid; `frame` is where the coordinates are read. A side whose samples all meet in one point is a pole (a sphere's ends), made exactly degenerate. A formula that does not parse, reads an unknown name, or fails or is not finite at some `(u, v)` (named: `z at u = 0.5, v = 1: sqrt of a negative number`), a coordinate that is not a length, no surface, a tolerance not reached within `max_points`, or a surface that passes through itself raises `BuildError`.

```python
NurbsSurface.from_height(z: str, x: 'tuple[float, float]' = (0.0, 1.0), y: 'tuple[float, float]' = (0.0, 1.0), params: 'dict[str, float] | None' = None, tolerance: 'float | None' = 0.001, degree: int = 3, max_points: 'int | None' = None) -> tuple[NurbsSurface, EquationSurfaceReport]
```
The height field `z` — a formula in `x` and `y` — over the rectangle `x` = (`x0`, `x1`), `y` = (`y0`, `y1`) as a surface, `x` and `y` its own parameters, beside an `EquationSurfaceReport`; as `NurbsSurface.from_equation()` otherwise.

```python
NurbsSurface.hermite(u: 'Iterable[float]', v: 'Iterable[float]', points: 'Iterable[Point3]', du: 'Iterable[Point3]', dv: 'Iterable[Point3]', twists: 'Iterable[Point3]') -> NurbsSurface
```
The bicubic Hermite surface through a grid (Rhino's `HermiteSurface`): `u` (at least 2) and `v` (at least 2) the grid's parameters, strictly rising; `points`, `du`, `dv` and `twists` a point for each node, node `(i, j)` at `i * len(v) + j` — its point, `dS/du`, `dS/dv` and `d2S/dudv`. Cubic both ways with a double knot at every inner grid parameter (C1 across), `2 len(u) x 2 len(v)` control points, through every point with the given derivatives. A grid under 2 x 2, parameters not strictly rising, lists of the wrong length or numbers not finite raises `BuildError`.

```python
nurbsSurface.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### SurfacePoint

```python
class SurfacePoint
```

The nearest point of a `NurbsSurface` to a query point: what `NurbsSurface.closest_point()` returns. Exact.

```python
surfacePoint.point  (attribute)
```
The point on the surface.

```python
surfacePoint.distance  (attribute)
```
The distance from the query point to `point`.

```python
surfacePoint.u  (attribute)
```
The surface's `u` parameter at `point`: among equal distances the lower `u`, then the lower `v`, answers.

```python
surfacePoint.v  (attribute)
```
The surface's `v` parameter at `point`.

```python
surfacePoint.normal  (attribute)
```
The surface's unit normal at `(u, v)` (`dS/du x dS/dv`), or the zero vector where it has none: a pole, where the partials are parallel.

```python
surfacePoint.boundary  (attribute)
```
`True` where `point` lies on an edge of the patch (`u` or `v` at an end of the domain) and the way to the query point is not along the normal: the edge, not the surface's interior, is what is nearest.

### SurfaceCurvature

```python
class SurfaceCurvature
```

How a `NurbsSurface` bends at a point: what `NurbsSurface.curvature()` returns, from its first and second fundamental forms. Every curvature is signed about `normal`: positive where the surface bends toward it. A cylinder of radius r reads one curvature 0 and the other `-1/r` or `1/r`, by which way the normal points.

```python
surfaceCurvature.k1  (attribute)
```
The larger principal curvature (`k1 >= k2`).

```python
surfaceCurvature.k2  (attribute)
```
The smaller principal curvature.

```python
surfaceCurvature.dir1  (attribute)
```
The unit tangent direction of `k1`; at an umbilic (`k1 == k2`) any orthonormal pair with `dir2`.

```python
surfaceCurvature.dir2  (attribute)
```
The unit tangent direction of `k2`.

```python
surfaceCurvature.gaussian  (attribute)
```
The Gaussian curvature, `k1 * k2`.

```python
surfaceCurvature.mean  (attribute)
```
The mean curvature, `(k1 + k2) / 2`.

```python
surfaceCurvature.normal  (attribute)
```
The unit normal the signs are taken about, `dS/du x dS/dv` normalised.

### CurvatureDerivative

```python
class CurvatureDerivative
```

How a `NurbsSurface`'s bending changes at a point along a direction: what `NurbsSurface.curvature_derivative()` returns, exactly, from the third derivatives. Curvatures are signed as `SurfaceCurvature` signs them; every rate is per unit length along `direction`.

```python
curvatureDerivative.k1  (attribute)
```
The larger principal curvature (`k1 >= k2`).

```python
curvatureDerivative.k2  (attribute)
```
The smaller principal curvature.

```python
curvatureDerivative.direction  (attribute)
```
The unit tangent the rates are taken along: the direction asked for, its part along the normal taken out.

```python
curvatureDerivative.d_k1  (attribute)
```
The rate of change of `k1` along `direction`.

```python
curvatureDerivative.d_k2  (attribute)
```
The rate of change of `k2` along `direction`.

```python
curvatureDerivative.d_gaussian  (attribute)
```
The rate of change of the Gaussian curvature along `direction`.

```python
curvatureDerivative.d_mean  (attribute)
```
The rate of change of the mean curvature along `direction`.

```python
curvatureDerivative.grad_k1  (attribute)
```
`k1`'s gradient on the surface: the tangent vector whose dot product with a unit tangent is the rate along it.

```python
curvatureDerivative.grad_k2  (attribute)
```
`k2`'s gradient on the surface.

```python
curvatureDerivative.grad_gaussian  (attribute)
```
The Gaussian curvature's gradient on the surface.

```python
curvatureDerivative.grad_mean  (attribute)
```
The mean curvature's gradient on the surface.

```python
curvatureDerivative.umbilic  (attribute)
```
The principal curvatures meet here (every point of a sphere) and have no derivative of their own: their rates and gradients are then the mean curvature's.

### CurveSurfaceFoot

```python
class CurveSurfaceFoot
```

The nearest points of a curve and a `NurbsSurface`: what `NurbsSurface.curve_closest_points()` returns, and a `NearestObject`'s answer for a surface. Exact. The surface's side is named as `SurfacePoint` names it, flat.

```python
curveSurfaceFoot.distance  (attribute)
```
The distance from `point_on_curve` to `point_on_surface`.

```python
curveSurfaceFoot.t  (attribute)
```
The curve's parameter at `point_on_curve`.

```python
curveSurfaceFoot.point_on_curve  (attribute)
```
The point on the curve.

```python
curveSurfaceFoot.point_on_surface  (attribute)
```
The point on the surface.

```python
curveSurfaceFoot.u  (attribute)
```
The surface's `u` parameter at `point_on_surface`.

```python
curveSurfaceFoot.v  (attribute)
```
The surface's `v` parameter at `point_on_surface`.

```python
curveSurfaceFoot.normal  (attribute)
```
The surface's unit normal at `(u, v)`, or the zero vector at a pole.

```python
curveSurfaceFoot.boundary  (attribute)
```
`True` where `point_on_surface` lies on an edge of the patch and the way to the curve is not along the normal.

```python
curveSurfaceFoot.crossing  (attribute)
```
`True` where the curve passes through the surface: `distance` is then exactly 0, at the earliest meeting in `t`. A curve that touches without passing through is distance 0 and `False`.

### Closest

```python
class Closest
```

The closest points between two solids' boundaries: what `Solid.closest()` returns, side `a` the solid asked and side `b` the other. Each side names the feature its point lies on.

```python
closest.distance  (attribute)
```
The distance between the two points.

```python
closest.on_a  (attribute)
```
The point on side `a`.

```python
closest.on_b  (attribute)
```
The point on side `b`.

```python
closest.kind_a  (attribute)
```
What side `a`'s point lies on: `"face"`, `"edge"` or `"vertex"`.

```python
closest.index_a  (attribute)
```
The kernel's id for side `a`'s feature.

```python
closest.edge_a  (attribute)
```
Side `a`'s edge as the index `Solid.edge_rows` uses; none for a face or a vertex, and for an edge the fillet table does not hold (a trim with no exact curve).

```python
closest.kind_b  (attribute)
```
What side `b`'s point lies on: `"face"`, `"edge"` or `"vertex"`.

```python
closest.index_b  (attribute)
```
The kernel's id for side `b`'s feature.

```python
closest.edge_b  (attribute)
```
Side `b`'s edge, as `edge_a`.

```python
closest.refined  (attribute)
```
A refined answer is never below the true minimum and within the tolerance of it wherever the face pair holding the minimum refines to its own nearest pair. Where a nearer candidate did not converge, or left its trims and its boundary search found nothing, the mesh's answer comes back instead with `refined` false: within `[d - 2/3 tolerance, d + tolerance]` of the true minimum `d`.

### Beziers

```python
class Beziers
```

What `Solid.silhouette_beziers()` returns: curves as cubic Béziers in double precision, four control points and four weights a curve. Unlike the reader's `Beziers`, the arrays are the wrapper's own — the kernel hands its buffer over and the wrapper releases it before the call returns — so there is nothing to outlive; they are read-only views over one copy kept alive by the arrays themselves.

```python
beziers.points  (attribute)
```
Four control points a curve, three doubles each: shape `(count, 4, 3)`.

```python
beziers.weights  (attribute)
```
A weight per control point, as doubles: shape `(count, 4)`. All ones for a polynomial curve, and the weights that make a circular arc exact for a rational one.

```python
beziers.count  (attribute)
```
How many curves. A `Beziers` is falsey when this is 0, the empty answer.

```python
beziers.copy() -> Beziers
```
The same arrays, writable and contiguous, in memory of your own.

### Hlr

```python
class Hlr
```

A hidden-line view of solids or meshes: what `hlr` and `hlr_mesh` return. Its lines, each seen or hidden, what the removal did, and the tolerance it worked at; placed on a drawing with `Page.add_view()`. Immutable. It holds a handle of the library's, freed as Lifetimes describes.

```python
hlr.lines  (attribute)
```
Every line, seen and hidden, as `HlrLine`s.

```python
hlr.visible() -> list[HlrLine]
```
The lines seen.

```python
hlr.hidden() -> list[HlrLine]
```
The lines hidden: a drawing's dashed ones.

```python
hlr.report  (attribute)
```
What the removal did, as counts and lengths: `candidates` (curves considered), `segments` (the view-plane Béziers they projected to), `crossings`, `pieces` (pieces classified), `degenerate` (pieces shorter than the tolerance on the view plane, an edge seen end-on: not drawn), `rays`, `mesh_hits`, `rejected`, `grazes`, `unsettled` (pieces the evidence could not settle, decided by two more samples), `mesh_only` (hits taken on the mesh's word, a face with no readable trims), `fallback_edges` (edges with no exact curve, drawn from their polyline), `failed_solids` (solids that could not be placed or meshed, and so neither draw nor hide), `candidate_length` and `degenerate_length` (lengths in space). A dictionary in Python; the typed wrappers' report has the same fields in their own spelling.

```python
hlr.tolerance  (attribute)
```
The tolerance the view was worked at, in model units: the one asked for, or the effective tolerance it resolved to.

### HlrLine

```python
class HlrLine(NamedTuple)
```

One line of an `Hlr`, as a named tuple: `kind` (`"sharp"`, `"smooth"`, `"outline"`, `"iso"` or `"boundary"`), `visible`, `solid` the index of the solid (or mesh) it belongs to in the list given, and `source`, what it is a span of — `("edge", id)`, `("face", index)` for a silhouette or an isocurve, or `("mesh_edge", a, b)`, a mesh edge's two vertices. Its curve is `beziers2d`, rational cubic Béziers on the view plane (z 0), and `beziers3d`, the same spans in space, Bézier for Bézier, each a `Beziers`; `length2d` is its length on the view plane and `length3d` in space, in model units.

### Hatch

```python
class Hatch
```

A hatch as a value, Rhino's `Hatch`: outer loops and holes on a plane, a pattern, its rotation (radians), scale and base point. Made by `Profile.hatch()`, read from a `.3dm` file (`Hatch.read_3dm()`) or taken from a sketch (`Sketch.hatch()`); drawn on a page with `Page.add_hatch_value()`. A pattern is a set of line families as in `.pat` files and DXF — each an angle, a base point, an offset to the next line and its dashes — and `ANSI31`, `ANSI37`, `ANSI32` (`STEEL`) and `SOLID` are presets of that model. The lines are clipped against the exact boundary, by Rhino's rule for a line through a vertex. Immutable. It holds a handle of the library's, freed as Lifetimes describes.

```python
Hatch.read_3dm(data: bytes, index: int) -> Hatch
```
Hatch object `index` of a `.3dm` file's bytes (V5 to V8, in file order), its pattern from the file's hatch-pattern table, in the file's units. Bytes that do not read or an index past the last raises `BuildError`.

```python
Hatch.count_3dm(data: bytes) -> int
```
How many hatch objects a `.3dm` file's bytes hold. Bytes that do not read raises `BuildError`.

```python
Hatch.pat_names(pat: str) -> list[str]
```
The names of the patterns `.pat` text defines, in order. Text that does not parse raises `BuildError`, naming the line.

```python
hatch.segments() -> list[tuple[tuple[float, float, float], tuple[float, float, float]]]
```
The pattern's lines clipped to the region, holes left out, as pairs of points in space: what Rhino's `CreateDisplayGeometry` draws. A solid fill has none.

```python
hatch.curves_3d() -> list[NurbsCurve]
```
The boundary loops as closed `NurbsCurve`s in space, outer loops first, then holes (Rhino's `Get3dCurves`).

```python
hatch.explode() -> list[NurbsCurve]
```
The hatch in pieces (Rhino's `Explode`): each pattern line as a straight `NurbsCurve`, then the boundary loops.

```python
hatch.transform(t: 'Transform | Sequence[float]') -> Hatch
```
A new hatch moved by a `Transform`: the plane, the loops and the base point carried, the pattern scaled with a uniform scale. A transform that flattens the plane raises `BuildError`.

```python
hatch.area_properties(accuracy: 'float | None' = None) -> AreaProperties
```
The region's `AreaProperties` in the hatch's plane: area, perimeter, centroid and second moments, holes subtracted, several outer loops added up, each figure to `accuracy` as a profile's are. Rhino 9 subtracts the holes from the area but adds their first moments; these subtract them.

```python
hatch.profile() -> Profile
```
The region as one `Profile` in the plane's coordinates, outline and holes. A hatch of more than one outer loop raises `BuildError`.

```python
hatch.frame() -> Frame
```
The hatch's plane as a frame: origin and the x, y and z axes.

```python
hatch.info() -> dict[str, Any]
```
What the hatch is, as JSON: `pattern`, `description`, `solid`, `angle`, `scale`, `base`, `loops`, `outer_loops`, `segments` (how many the pattern draws) and `lines` (the pattern's line families, placed).

```python
hatch.pattern_pat() -> str
```
The hatch's pattern as `.pat` text, its numbers in their shortest exact form, so it reads back bit for bit.

### Page

```python
class Page
```

A flat drawing page: hidden-line views, model views with the projected, section, detail and broken views derived from them, dimensions, hole tables, centre marks, notes, GD&T frames, balloons, parts lists and revision tables, profiles, hatches and text placed on it, on a sheet of paper with a border and a title block if it is given one, written as SVG, as PDF or as DXF R2000 (`AC1015`) that CAD programs open. `Page(units)` makes an empty one in millimetres (the default), centimetres, metres, inches, feet or no unit, written into the DXF's header. Layers are made on first use: a view's own — `visible` (seen sharp and boundary edges, 0.5 mm), `outline` (seen silhouettes, 0.5 mm), `smooth` (0.25 mm, grey), `iso` (0.18 mm, grey) and `hidden` (every hidden line, dashed, 0.25 mm) — and any other name continuous, colour 7. Mutable: each `add_*` changes the page. It holds a handle of the library's, freed as Lifetimes describes.

```python
page.add_view(view: Hlr, at: 'Point2' = (0.0, 0.0), scale: float = 1.0) -> Page
```
A view's lines (`Hlr`) on the page, a view point `p` landing at `at + scale * p`: each line as the entities that draw it best — lines, arcs, circles, elliptical arcs, splines — on the view's layers.

```python
page.add_profile(profile: Profile, at: 'Point2' = (0.0, 0.0), layer: 'str | None' = None) -> Page
```
A `Profile`'s outline and holes on `layer` (`None`: `0`), moved by `at`.

```python
page.add_hatch(profile: Profile, pattern: str = 'ANSI31', angle: float = 0.0, scale: float = 1.0, at: 'Point2' = (0.0, 0.0), layer: 'str | None' = None) -> Page
```
A `Profile` hatched, its holes left out, on `layer` (`None`: `hatch`), moved by `at`: `pattern` `SOLID`, `ANSI31`, `ANSI37` or `ANSI32` (also `STEEL`), any case, turned `angle` radians, its spacing times `scale`. Another pattern name raises `BuildError`.

```python
page.add_hatch_value(hatch: 'Hatch', at: 'Point2' = (0.0, 0.0), layer: 'str | None' = None) -> Page
```
A `Hatch` on the page, moved by `at`, on `layer` (`None`: `hatch`): its loops and its pattern as placed, read in its plane's coordinates. A pattern that is not built in goes to DXF with its own definition.

```python
page.add_text(text: str, at: 'Point2', height: float, angle: float = 0.0, halign: str = 'left', valign: str = 'baseline', layer: 'str | None' = None) -> Page
```
One line of `text` on `layer` (`None`: `text`) at `at`, `height` tall, turned `angle` radians; `halign` `left` (default), `center` or `right`, `valign` `baseline` (default), `bottom`, `middle` or `top`.

```python
page.add_flat_pattern(flat: 'FlatPattern', at: 'Point2' = (0.0, 0.0), extents: bool = True, table: bool = False, labels: bool = True, notes: bool = False, dimensions: bool = False, folded: bool = False) -> Page
```
A `FlatPattern` at `at`, 1:1: the outline on layer `OUTLINE`, each bend line on `BEND_UP` (green) or `BEND_DOWN` (red); `extents` adds the zones' edges on `BEND_EXTENT`, `table` a ruled table of the bends under the outline on `BEND_TABLE` (number, direction, angle, inner radius, K-factor, allowance, deduction), `labels` a label on each bend line, `notes` a bend note under each (`UP 90° R1`) on `BEND_NOTE`, `dimensions` the flat's overall width and height on `DIMENSION` (lines, arrowheads and text), and `folded` the folded part's front view right of the flat, at its scale, on `FOLDED` and `FOLDED_HIDDEN`.

```python
page.add_model_view(solids: 'Solid | list[Solid]') -> int
```
A model view of one or more `Solid`s, drawn by hidden-line removal; returns the view's number. The options: `view` (`front` — the default, looking along +Y with Z up --, `back`, `top`, `bottom`, `right`, `left` or `iso`), or `direction` and `up`; `at` (where the view's centre lands on the page), `scale`, `hidden` (hidden lines dashed), `smooth` (tangent edges, on by default), `label` and `tolerance`. In the statically typed languages the options are one JSON object as text; elsewhere a map of them. An unknown option raises `BuildError`, naming the options there are.

```python
page.add_derived_view(parent: int, kind: str) -> int
```
A view derived from another, by `kind`; returns its number. `projected`: `side` right, left, above or below, folded by the glass box (`angle` `third`, the default, or `first`), aligned with its parent. `auxiliary`: `line`, two points of the parent's view; it looks square to that edge. `section`: `line` — two points for a full section, more for a stepped one whose legs run along and square to the first, half a section where it stops inside the part; `aligned` with three points turns the second leg onto the first --, `letter` (labelled `SECTION A-A`), `hatch` (a pattern name, or one a solid) and `uncut` (solids drawn whole). The cut is hatched 45° and 135° solid by solid, and the section line with its arrows and letters is drawn on the parent. `detail`: `centre` and `radius` in the parent's view and `letter`; the circle's content enlarged (`scale` default twice the parent's) and labelled `DETAIL B SCALE 2:1`. Every kind also takes `at`, `distance`, `scale`, `hidden`, `smooth` and `label`.

```python
page.add_view_break(view: int, start: float, end: float, axis: str = 'x', gap: float = 6.0) -> int
```
A break across a view: the band from `start` to `end` along the view's `axis` (`x` or `y`, in the view's own model units) left out, `gap` page units (default 6) shown between two break lines; everything past it moves up. Dimensions keep their true values. Returns the band's number.

```python
page.add_dimension(view: int, kind: str) -> int
```
A dimension on a view, measured from the exact model in the view's own coordinates, so a view's scale or break never changes the value; returns how many were added. `kind`: `horizontal`, `vertical` or `aligned` between `a` and `b` (or an `edge`'s ends); `radius` or `diameter` of a circular `edge`; `angular` at `vertex` between the rays to `a` and `b` (or two `edges` sharing an end); `ordinate_x` or `ordinate_y` of `a` from `datum`; `auto` for the view's overall extents, its holes grouped by size (`2× Ø6`) and their ordinates. A point is `[x, y, z]`, `{"point": [x, y, z]}`, `{"vertex": i}` or `{"edge": i, "at": "start" | "end" | "middle" | "centre"}`; `solid` picks one of the view's solids. Written with `prefix`, `suffix`, `text` (`<>` stands for the value) or `value` (radians for an angle, which is still shown in degrees, `45°`); `offset`, `leader_angle` (radians counter-clockwise from the view's x, pi/4 by default) and `text_height` place it. Drawn as lines, filled arrows and text on the layer `dimensions`.

```python
page.add_sketch_dimensions(view: int, sketch: 'Sketch') -> int
```
A `Sketch`'s dimensional constraints placed on a view, showing their values: distances and lengths aligned (horizontal and vertical ones along the view's axes when the sketch's axes show that way), radii, diameters and angles. The sketch lies in the plane through `origin` with `normal` and x axis `x` (by default the XY plane); driven constraints are left out unless `driven` is true. Returns how many were placed; one the view sees edge-on is skipped.

```python
page.add_hole_table(view: int) -> int
```
A hole table for a view: the holes of its solids seen end-on — found on the body, through, blind or counterbored --, tagged A1, A2, ... on the view (`tags`, on by default), positioned from `datum` (a model point; by default the view's lower-left corner) and listed TAG, X, Y, SIZE (`Ø6 THRU`, `Ø6 ↓10`, `Ø11 ↓3, Ø6.6 THRU`), grouped by size. `at` places the table's top-left corner, `text_height` its text. Returns how many holes it lists.

```python
page.set_paper(size: 'str | Sequence[float]' = 'iso-a3') -> Page
```
Gives the page a sheet of paper, replacing any it had: `size` `iso-a0` ... `iso-a4`, `ansi-a` ... `ansi-e` or `[width, height]` mm (default `iso-a3`), `orientation` `landscape` (default) or `portrait`, `margin` (one number or `[left, right, top, bottom]` mm; ISO 5457's 20, 10, 10, 10), `border`, `zones` (an ISO 5457 grid, about 50 mm a zone, or `[columns, rows]`), `projection` (`third`, the default, or `first`: the symbol in the title block) and `title_block` — the ISO 7200 layout, `False`, or `{"template", "fields"}` with a template of the caller's own cells. The title block's fields fill from the first model view's first solid: `title` from its `name`, `number` from `part_number`, `material`, `revision`, `author`, `date`, `company`, and `mass` declared or worked out from the volume and the material's density; `scale` from the views and `sheet` `1 / 1`. The caller's `fields` win. With paper, the page's SVG and PDF are the paper's size, its bottom-left corner the page origin.

```python
page.set_layer(name: str) -> Page
```
Defines or restyles a layer: `colour` (`[r, g, b]` from 0 to 1, or a colour index 1 to 255), `weight` (mm) and `linetype` (`continuous`, `hidden`, `center` or `phantom`). A built-in layer restyled keeps the new style. SVG, DXF and PDF all draw it.

```python
page.add_annotation(view: int, kind: str) -> int
```
Annotations on a view, or loose on the sheet with view -1; returns how many were added. `kind`: `note` (`text` or `lines`, with `leader` or `leaders` ending in an `arrow` or a `dot`), `balloon` (`item`), `gdt` (a feature-control frame: `characteristic` — `straightness`, `flatness`, `circularity`, `cylindricity`, `profile_line`, `profile_surface`, `angularity`, `perpendicularity`, `parallelism`, `position`, `concentricity`, `symmetry`, `circular_runout` or `total_runout` --, `tolerance`, `diameter`, `modifier` `M` or `L`, up to three `datums`), `datum` (`letter`), `surface_finish` (`process` `any`, `removal` or `no_removal`, `ra` or `text`, `angle` in radians), `centre_marks` and `centre_lines` (every circle the view sees end-on, every cylinder side-on), `centre_mark` and `centre_line` one at a time, or `pmi` (the view's solids' PMI as notes and frames, `items` to pick some). On a view a point is a model reference — `[x, y, z]`, `{"point"}`, `{"vertex"}`, `{"face"}`, `{"edge", "at"}` — so it follows the view's breaks; loose, it is a point on the paper. `at` places the label; `layer` and `text_height` (3.5) style it.

```python
page.add_table(kind: str = 'general', rows: 'Sequence[Any]' = ()) -> int
```
A table on the sheet: `kind` `revision` (REV, DESCRIPTION, DATE, BY from `rows`, each `{"rev", "description", "date", "by"}` or a list; in the frame's top-right corner) or `general` (`rows`, the first the header). `at` places its top-left corner, `text_height` (2.5) its text. Returns its row count, the header not counted.

```python
page.add_parts_list(assembly: 'Assembly') -> int
```
A parts list from an `Assembly`'s bill of materials (`Assembly.bom()`): ITEM, QTY and the `columns` (property keys; `part_number`, `name` and `material` by default), `mode` and `group_by` as the bill takes them, above the title block or at `at`. `balloons` names a view: a balloon on it for each row one of the view's solids matches, numbered with the row's item and set on a ring outside the view. Returns the row count.

```python
page.pdf(path: 'FilePath | None' = None) -> bytes
```
The page as a one-page PDF: the paper's size (without paper, its extents and a 10 mm margin), each layer an optional content group in its colour, weight and linetype, text in Helvetica. `pages_pdf` puts several pages in one document.

```python
page.info() -> dict
```
What the page holds: its views (kind, parent, label, letter, scale, the paper box, direction, up, line, hatch and hatched-area counts), dimensions (view, kind, value — model units, radians for an angle — and text, an angle's in degrees as `45°`), tables (view, rows), the paper (size, width, height and the title block's fields as filled), annotations (kind, view, text), balloons (item, view) and layers (name, colour, weight, linetype) — an object, or its JSON text in the statically typed languages.

```python
page.svg() -> str
```
The page as an SVG document, one group per layer.

```python
page.dxf() -> str
```
The page as DXF R2000 (`AC1015`) text: the same text for the same page. `dxf_profiles` reads its closed loops back.

### DrawingFile

```python
class DrawingFile
```

A drawing file read whole: a DXF file, text or binary, or a .dwg file — it reads .dwg files from R2000 to 2018. The bytes choose the reader, not the file's name. Model space is drawn as it is read: lines, arcs, circles, ellipses, polylines, splines, hatches, solids, text, dimensions, tables, leaders and the blocks it inserts, with frozen and off layers hidden. What a read leaves out is counted by name in `DrawingFile.skipped`, never dropped silently. Each layout draws as its sheet: its own entities, and each viewport's view of model space placed, scaled and clipped to the viewport, in paper units.

Bytes neither reader reads raises `BuildError`, naming the format and why. Close it when done, or let the language's scope do it; see Lifetimes.

```python
DrawingFile.read(path: 'FilePath') -> DrawingFile
```
The drawing file at `path`, a .dxf or a .dwg (the bytes decide which). A file that cannot be read raises `BuildError`.

```python
DrawingFile.from_bytes(data: bytes) -> DrawingFile
```
The drawing file in `data`, a .dxf's or a .dwg's bytes. Bytes neither reader reads raises `BuildError`, naming the format and why.

```python
drawingFile.close() -> None
```
Free this handle now. A second call does nothing; any other call after it raises `BuildError`. Leaving the scope that owns it does the same.

```python
drawingFile.entity_count: int  (property)
```
How many entities model space draws.

```python
drawingFile.layers: list[str]  (property)
```
The layers' names, in the file's order, `0` first.

```python
drawingFile.skipped: dict[str, int]  (property)
```
What model space's read left out, by name, with how many of each: an entity kind not drawn (`POINT (not drawn)`), `on a hidden layer`, `on paper space (drawn by its layout)` and the like.

```python
drawingFile.layouts: list[str]  (property)
```
The layouts' names in tab order, `Model` first; a file without layouts has `Model` alone.

```python
drawingFile.images: list[str]  (property)
```
Each raster image's file, as the drawing names it (often relative to the drawing); empty where an image names none. Images are not drawn.

```python
drawingFile.svg(layout: 'str | None' = None) -> str
```
The drawing of `layout` (any case) as an SVG document: model space for `None` or `"Model"`, otherwise the layout's sheet. A name that is not a layout raises `BuildError`, listing the layouts.

```python
drawingFile.dxf(layout: 'str | None' = None) -> str
```
The drawing of `layout`, as `DrawingFile.svg()` chooses it, as DXF R2000 (`AC1015`) text.

```python
drawingFile.profiles(tolerance: 'float | None' = None) -> list[Profile]
```
Model space's closed loops as `Profile`s, chained and nested as `dxf_profiles` does; `tolerance` `None` or 0: the effective tolerance over the drawing's extents.

### Box

```python
class Box
```

An axis-aligned box: `lo` and `hi`, three numbers each. The broad phase's own shape (`Solid.bounds_box()`, `Collider`'s own boxes): cheap to move and to test against another before anything is meshed.

```python
box.lo  (attribute)
```
The box's low corner.

```python
box.hi  (attribute)
```
The box's high corner.

```python
box.move(frame: FrameLike) -> Box
```
This box moved by `frame` (rigid), boxed again on the world axes — not this box's corners individually moved, which would not in general be a box at all: the *bounding* box of the moved corners. A `frame` not twelve finite numbers or not rigid raises `BuildError`.

```python
box.overlaps(other: 'Box') -> bool
```
Whether this box and `other` share a point (touching counts).

### Region

```python
class Region
```

One region of space a solid's faces bound, as `Solid.regions()` returns it: a value, equal by value, that does not change. `Solid.region_solid()` takes a finite one as a solid of its own.

```python
region.index  (attribute)
```
Its index in `Solid.regions()`: 0 for the infinite region.

```python
region.finite  (attribute)
```
`False` for region 0, the one reaching to infinity; `True` for every other.

```python
region.box  (attribute)
```
The `Box` round the faces bounding it.

```python
region.sides  (attribute)
```
Every face side bounding it, as `FaceSide` values, ascending by face and then sense (-1 first).

```python
region.shells  (attribute)
```
How many connected boundaries it has: 1, plus one per void inside it.

### FaceSide

```python
class FaceSide
```

One side of one face, as a `Region` lists its sides: a value, equal by value.

```python
faceSide.face  (attribute)
```
The face's index in the solid.

```python
faceSide.sense  (attribute)
```
+1 for the side the face's normal points to, -1 for the other. A solid's inside is behind its faces, at -1.

### ColliderStats

```python
class ColliderStats
```

Counts of one `Collider.check()` call, as `Collider.stats` returns them (all zero before the first call): the candidate pairs `considered`, how many of them the world boxes and the oriented boxes cleared, how many the share left to another call, how the rest were answered (`cached`, `closed_form`, `meshed`), and how many were `refused`. `confirmed` is the subset of `meshed` that were thin mesh-path overlaps sent to `Solid.common()` itself for a final answer.

```python
colliderStats.considered  (attribute)
```
The candidate pairs looked at: every pair of parts in different groups, less any in `allowed` or `skipped_share`.

```python
colliderStats.world_boxes  (attribute)
```
Of those, how many two world boxes (`Box.overlaps()`) cleared at once — decided apart with no oriented test.

```python
colliderStats.oriented_boxes  (attribute)
```
Of the rest, how many `boxes_apart` cleared — decided apart on the parts' own oriented boxes.

```python
colliderStats.skipped_share  (attribute)
```
Pairs this call's `share` left to another call, not decided here at all.

```python
colliderStats.cached  (attribute)
```
Pairs answered from an earlier pose's cache rather than worked afresh.

```python
colliderStats.closed_form  (attribute)
```
Pairs decided by an exact formula (both parts a shape the kernel has one for), no mesh built.

```python
colliderStats.meshed  (attribute)
```
Pairs that needed a mesh-against-mesh test to decide.

```python
colliderStats.refused  (attribute)
```
Pairs that could not be decided at all — each a `CollisionHit` with `kind` `"refused"`.

```python
colliderStats.confirmed  (attribute)
```
Of `meshed`, how many thin mesh-path overlaps were sent on to `Solid.common()` itself for a final answer.

### CollisionHit

```python
class CollisionHit
```

One pair `Collider.check()` found overlapping (`kind` `"overlap"`), or could not decide (`kind` `"refused"`, `text` says why), as plain data. `positions`/`normals` are world xyz triples, three per triangle (unwelded); `indices` indexes them — all empty for a refused pair. `depth` is the thinnest side of the overlap's world box, 0 for a refused pair.

`CollisionHit.solid()` rebuilds the exact overlap now, from the frames `Collider.check()` found it at; this keeps the check call's own answer alive behind every hit of it until the last one is let go, freeing it only then.

```python
collisionHit.a  (attribute)
```
The first part's index, as given to `Collider`.

```python
collisionHit.b  (attribute)
```
The second part's index.

```python
collisionHit.kind  (attribute)
```
`"overlap"` or `"refused"`.

```python
collisionHit.depth  (attribute)
```
The thinnest side of the overlap's world box; 0 for a refused pair.

```python
collisionHit.text  (attribute)
```
Why a refused pair could not be decided; empty for an overlap.

```python
collisionHit.positions  (attribute)
```
The overlap solid's mesh positions, world xyz triples, three per triangle (unwelded); empty for a refused pair.

```python
collisionHit.normals  (attribute)
```
The overlap solid's mesh normals, matching `positions`; empty for a refused pair.

```python
collisionHit.indices  (attribute)
```
Indices into `positions`/`normals`; empty for a refused pair.

```python
collisionHit.solid() -> Solid
```
The exact overlap of this pair at the frames `Collider.check()` found it at, as a new `Solid`. raises `BuildError` for a refused pair (`kind` `"refused"`) or a `check` answer already closed some other way.

### Clash

```python
class Clash
```

One pair `clash` or `Collider.clash()` found, as plain data. `kind` is `"penetrating"` (the volumes overlap), `"touching"` (the boundaries are within the tolerance of each other), `"too_close"` (apart by more than the tolerance but less than the clearance) or `"refused"` (the pair could not be decided; `text` says why). The feature fields are `Closest`'s, flat: what each point lies on, by the kernel's id and the `Solid.edge_rows` index; for a penetrating or refused pair there is no closest point, so `kind_a` and `kind_b` are `"none"` and `index_*` and `edge_*` are none.

`Clash.solid()` and `Clash.intersect()` are built on demand, from the placement the pair was found at; the answer of the call that found the rows is kept alive behind every row of it until the last one is let go, freeing it only then.

```python
clash.a  (attribute)
```
The first part's index: in the one set, or in the collider (then `a < b`); in `clash` with two sets, an index into `parts`.

```python
clash.b  (attribute)
```
The second part's index; with two sets, an index into `others`.

```python
clash.kind  (attribute)
```
`"penetrating"`, `"touching"`, `"too_close"` or `"refused"`.

```python
clash.distance  (attribute)
```
The gap between the two boundaries; 0 for a penetrating or refused pair.

```python
clash.on_a  (attribute)
```
A world point on part `a`: the closest of the pair; for a penetrating pair the centre of the overlap's world box; the origin for a refused one.

```python
clash.on_b  (attribute)
```
The matching world point on part `b`, as `on_a`.

```python
clash.kind_a  (attribute)
```
What `on_a` lies on, as `Closest.kind_a`: `"face"`, `"edge"` or `"vertex"`; `"none"` for a penetrating or refused pair.

```python
clash.index_a  (attribute)
```
The kernel's id for part `a`'s feature; none for a penetrating or refused pair.

```python
clash.edge_a  (attribute)
```
Part `a`'s edge as the index `Solid.edge_rows` uses, as `Closest.edge_a`; none for a face, a vertex, an edge the fillet table does not hold, and a penetrating or refused pair.

```python
clash.kind_b  (attribute)
```
What `on_b` lies on, as `kind_a`.

```python
clash.index_b  (attribute)
```
The kernel's id for part `b`'s feature, as `index_a`.

```python
clash.edge_b  (attribute)
```
Part `b`'s edge, as `edge_a`.

```python
clash.refined  (attribute)
```
Whether the distance was measured on the exact surfaces, as `Closest.refined`; false for a penetrating or refused pair.

```python
clash.depth  (attribute)
```
The thinnest side of a penetrating pair's overlap box; 0 for any other.

```python
clash.text  (attribute)
```
Why a refused pair could not be decided; empty otherwise.

```python
clash.solid() -> Solid
```
The exact shared volume of this penetrating pair, at the placement it was found at, as a new `Solid`. raises `BuildError` for a pair that is not penetrating.

```python
clash.intersect() -> Intersection
```
Where this pair's two parts cross or coincide at the placement it was found at, as `Solid.intersect()` reports it: a touching pair's shared face is an overlap region. raises `BuildError` for a refused pair.

### SweptClash

```python
class SweptClash
```

One pair `swept_clash` or `Collider.swept_clash()` found to clash somewhere on the path, as plain data: when it first came within the clearance, the `Clash` there, and every time range it stays in clash. Times are in pose units: pose `k` is at time `k`, and a time between two poses is the fraction of the way from one to the next.

```python
sweptClash.a  (attribute)
```
The first part's index: in the one set, or in the collider (then `a < b`); in `swept_clash` with two sets, an index into `parts`.

```python
sweptClash.b  (attribute)
```
The second part's index; with two sets, an index into `others`.

```python
sweptClash.first_time  (attribute)
```
The first time the pair came within the clearance, found to within the tolerance over the pair's speed; for a refused pair, the time it was refused at.

```python
sweptClash.first  (attribute)
```
The `Clash` at `first_time` — its kind, distance, points, features and depth — at the frames the motion places the two parts at that time, so its `Clash.solid()` and `Clash.intersect()` rebuild the contact there. A pair refused on the way (a part that will not mesh closed, or more than `max_steps` tests) has a `"refused"` first, whose `text` says why.

```python
sweptClash.intervals  (attribute)
```
The time ranges the pair stays in clash, as `(start, end)` pairs, ascending and disjoint; the first starts at `first_time`. An end is found to within `resolution` while the parts share volume, and two ranges closer than that may be one; a range across a pose is one range. Empty for a refused pair.

### Collider

```python
class Collider
```

Parts meshed once, asked pose after pose which of them interfere: `solids` at rest, meshed at `tolerance` (0.05 by default); `groups` one group index per solid (`None`: each solid its own group — `Collider.check()` then takes one frame per solid, and refuses a `groups` of any other length); `allowed` pairs of part indices never tested (designed contacts, by part index, flat: `(a0, b0, a1, b1, ...)`). Close it when done, or let the language's scope do it; see Lifetimes.

```python
collider.group_count: int  (property)
```
How many groups this collider has — the highest group index past the constructor, plus one.

```python
collider.stats: ColliderStats  (property)
```
Counts of the last `Collider.check()` call, as a `ColliderStats` (all zero before the first one).

```python
collider.check(frames: Iterable[FrameLike], share: tuple[int, int] | None = None) -> list[CollisionHit]
```
The pairs that interfere, or could not be decided, with each group placed at its matching frame in `frames` (one `Frame`, or twelve numbers, per group, in group order), as `CollisionHit` values. `share`: `None`, every pair past the box filters is decided now; `(k, n)`, only those whose index is `k` modulo `n` — the shares of one pose are disjoint and cover it, so a caller splits one pose's work across `n` workers and puts the answers back together. Overlap is all `check` answers; the parts that touch or lie within a clearance of each other are `Collider.clash()`'s. `frames` not the collider's own `Collider.group_count`, a frame that is not twelve finite numbers or not rigid, or a `share` with `k >= n`, raises `BuildError`.

```python
collider.clash(frames: Iterable[FrameLike], clearance: float = 0.0, share: tuple[int, int] | None = None) -> list[Clash]
```
Every pair of parts that penetrates, touches or lies within `clearance` of the other, as `Clash` rows in pair order, with each group placed at its matching frame in `frames` (as `Collider.check()`, which answers overlap alone). The four kinds, their order of decision and the `clearance` are `clash`'s; the tolerance is the one the collider was built with. `share` as for `check`: the rows of the shares of one pose are disjoint and cover it. A pair's distance is measured on a closest mesh of each part, built at a third of the tolerance the first time a pair needs it and kept for the collider's lifetime, so a later pose pays only the measuring. `clearance` negative or not finite, the wrong number of frames, a frame that is not twelve finite numbers or not rigid, or a `share` with `k >= n` raises `BuildError`. The motion between poses is `Collider.swept_clash()`'s question.

```python
collider.swept_clash(poses: Iterable[Iterable[FrameLike]], clearance: float = 0.0, resolution: float = 0.001, max_steps: int = 100000, share: tuple[int, int] | None = None) -> list[SweptClash]
```
Every pair of parts that penetrates, touches or comes within `clearance` of the other anywhere on the path through `poses` — not only at the poses — as `SweptClash` rows in pair order, each with the first time it does and the time ranges it stays in clash. `poses` is two or more poses, each the `frames` `Collider.clash()` takes (one per group); time runs in pose units, pose `k` at time `k`.

Between two poses each group moves rigidly about a pivot, the centre of its rest box: the pivot on the straight line between its two places, the rotation turning at a steady rate the shorter way round, so at each pose a group is exactly where that pose puts it. A part swinging about a far hinge cuts the chord between two poses: add poses where the true path matters.

The answer is not sampled. Each pair is stepped by conservative advancement: the gap is measured, and the next step is as long as the gap allows at the fastest the two parts can close on each other, so the guarantee is that **no moment where the true gap is below `clearance` less the tolerance (for `clearance` 0: no penetration deeper than the tolerance) falls between two steps**, and the first time is found to within the tolerance over that speed. While the parts share volume, how deep they are bounds how long they must stay so. `resolution` (in (0, 1], a fraction of a segment, 1e-3 by default) is how closely an interval's end is found; `max_steps` (100,000 by default) the tests one pair may take over the whole path — a pair that needs more, typically a thin part grazing another at speed, is a `"refused"` row whose `first.text` says so; raise it or add poses.

Pairs come from the swept boxes first: each part's box over a segment, both poses' boxes joined and grown by how far its rotation can carry a point off the chord. A pair whose swept boxes never come within the clearance is not stepped at all. `share` as for `Collider.check()`, over the pairs whose swept boxes meet: the shares of one call are disjoint and cover it. The pose caches `Collider.check()` and `Collider.clash()` keep are neither read nor filled (each time on the path is a new placement); the parts' meshes are made as those calls make them, and kept.

Fewer than two poses, a pose with the wrong number of frames, a frame that is not twelve finite numbers or not rigid, `clearance` negative or not finite, `resolution` outside (0, 1], `max_steps` 0, or a `share` with `k >= n` raises `BuildError`.

```python
collider.close() -> None
```
Free this handle now. The garbage collector, or the language's scope, does it otherwise.

### ThicknessGauge

```python
class ThicknessGauge
```

Wall thickness over `solids`, measured against each other: each solid meshed once at `tolerance` — absolute, in model units (0.01 by default) — and indexed, then asked reading after reading. A reading's `body` is the solid's index in `solids`. The gauge keeps its own reference to the bodies, so it answers on after they are closed. Close it when done, or let the language's scope do it; see Lifetimes. A `tolerance` not positive and finite raises `BuildError`.

The rule reads the measuring mesh (`ThicknessGauge.mesh()`). From a point P the thickness is the distance to the nearest triangle that opposes P's own face (their normals more than 89 degrees apart) with P on or behind its plane — not a ray cast along the normal, so a box's corner reads the plate's thickness, not the diagonal. A triangle with a vertex exactly at P is skipped; where one of those meets P's own face at an interior angle under `sharp_angle` radians, P is a knife edge and reads 0. A point with no such triangle, or one further than `maximum`, gives no reading: readings are dropped, not clamped. Each reading then carries the opposite point refined onto its exact face (`Thickness.exact_thickness`), and the diameter of the largest ball tangent at P that holds none of the surfaces (`Thickness.sphere`). The two differ on a tilted wall: the rule reads the perpendicular foot, so a right wedge reads 3.54 at a point where the ball that fits there is 4.14 across; the ball is the wall's inscribed thickness.

```python
thicknessGauge.tolerance: float  (property)
```
The tolerance the gauge meshed its bodies at.

```python
thicknessGauge.thickness(maximum: float, sharp_angle: float = 0.0) -> list[Thickness]
```
One `Thickness` per measuring-mesh vertex that reads within `maximum`, by body then vertex; `sharp_angle` (radians, 0 by default) sets which vertices are knife edges. `maximum` not positive and finite, or `sharp_angle` negative or not finite, raises `BuildError`.

```python
thicknessGauge.thickness_at(body: int, face: int, point: Point3, maximum: float, sharp_angle: float = 0.0) -> Thickness | None
```
The reading at `point`'s foot on face `face` of body `body`, its `vertex` `None`: the foot read against the exact tangent plane there, so a wall is measured between the mesh's vertices too. `None` where the foot lies off the face, or the wall there is thicker than `maximum`. A body or a face past the end, a `point` not finite, or a bad `maximum` or `sharp_angle` raises `BuildError`.

```python
thicknessGauge.thickness_at_face(body: int, face: int, at: Point3 | None = None, *, maximum) -> FaceThickness | None
```
One figure for face `face` of body `body`, as a `FaceThickness`, the other bodies measured with it: at `at`'s foot on the face, or with no `at` over the face's vertices. `maximum` has no default. `None` where nothing on the face reads within `maximum`, or `at`'s foot lies off the face. A body or a face past the end, an `at` not finite, or `maximum` not positive and finite raises `BuildError`.

```python
thicknessGauge.mesh(body: int) -> ThicknessMesh
```
Body `body`'s measuring mesh, as a `ThicknessMesh`: the mesh a reading's `vertex` indexes, copied out, so it outlives the gauge. A body past the end raises `BuildError`.

```python
thicknessGauge.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### Thickness

```python
class Thickness
```

One wall-thickness reading on a solid, as plain data: what `ThicknessGauge.thickness()`, `ThicknessGauge.thickness_at()` and `thickness` return. Points are three numbers.

```python
thickness.body  (attribute)
```
The body read: its index among the gauge's solids.

```python
thickness.vertex  (attribute)
```
The vertex of that body's `ThicknessGauge.mesh()` the reading is at; `None` for a reading at a point (`ThicknessGauge.thickness_at()`).

```python
thickness.face  (attribute)
```
The face of `body` that `point` lies on.

```python
thickness.point  (attribute)
```
Where the wall is read.

```python
thickness.thickness  (attribute)
```
The rule's figure on the measuring mesh: the distance from `point` to `opposite`; 0 on a knife edge.

```python
thickness.opposite  (attribute)
```
The nearest point on the opposing triangle; `point` itself on a knife edge.

```python
thickness.opposite_body  (attribute)
```
The body `opposite` lies on: the gauge's bodies are measured against each other.

```python
thickness.opposite_face  (attribute)
```
The face of `opposite_body` that `opposite` lies on.

```python
thickness.knife  (attribute)
```
Whether `point` is a knife edge: thickness 0, `opposite` equal to `point`.

```python
thickness.exact_thickness  (attribute)
```
The distance from `point` to `exact_opposite`: the figure to compare with a closed form.

```python
thickness.exact_opposite  (attribute)
```
`opposite` moved onto its face's exact surface, where that foot lies within the tolerance of it and inside the face's trims; otherwise `opposite` itself.

```python
thickness.sphere  (attribute)
```
The diameter of the largest ball tangent at `point` that holds none of the surfaces — the wall's inscribed thickness, which on a tilted wall is more than `thickness`; `None` where no ball up to `maximum` is bounded, and 0 on a knife edge.

### FaceThickness

```python
class FaceThickness
```

One face's wall thickness, as plain data: what `ThicknessGauge.thickness_at_face()` and `Solid.thickness_at_face()` return when something on the face reads. Over the face's vertices, `thickness` is the median of their exact readings, each vertex counting once (by vertex count, not by area); at a point, `thickness`, `min` and `max` are the one reading. The figure is meant for plate-like faces: by the rule a solid cylinder's side face (radius 5) reads about 7.07, 5√2, the chord to the first opposing facet past a quarter turn — not its diameter, and not uniform.

```python
faceThickness.thickness  (attribute)
```
The median of the face's readings, or the reading at the point asked.

```python
faceThickness.min  (attribute)
```
The thinnest reading on the face.

```python
faceThickness.max  (attribute)
```
The thickest reading on the face.

```python
faceThickness.uniform  (attribute)
```
Whether `max - min` is within the gauge's tolerance; a very gentle taper reads as uniform.

### ThicknessMesh

```python
class ThicknessMesh
```

A body's measuring mesh, copied out of the gauge: what `ThicknessGauge.mesh()` returns. Its vertices are split per face — no vertex is shared between two faces — so each carries its own face's exact normal.

```python
thicknessMesh.positions  (attribute)
```
One point per vertex; a reading's `vertex` indexes them.

```python
thicknessMesh.normals  (attribute)
```
One unit outward normal per vertex, its face's exact surface normal.

```python
thicknessMesh.triangles  (attribute)
```
Three vertex indices per triangle.

```python
thicknessMesh.faces  (attribute)
```
The face of the body each triangle lies on.

### MeshThickness

```python
class MeshThickness
```

One reading on a plain mesh, as plain data: what `mesh_thickness` returns. Points are three numbers.

```python
meshThickness.mesh  (attribute)
```
The mesh read: its index among the meshes passed.

```python
meshThickness.vertex  (attribute)
```
The vertex of that mesh the reading is at.

```python
meshThickness.thickness  (attribute)
```
The distance from `point` to `opposite`; 0 on a knife edge.

```python
meshThickness.point  (attribute)
```
The vertex's position.

```python
meshThickness.opposite  (attribute)
```
The nearest point on the opposing triangle; `point` itself on a knife edge.

```python
meshThickness.opposite_mesh  (attribute)
```
The mesh `opposite` lies on: the meshes are measured against each other.

```python
meshThickness.opposite_triangle  (attribute)
```
The triangle of `opposite_mesh` that `opposite` lies on.

```python
meshThickness.knife  (attribute)
```
Whether the vertex is a knife edge: thickness 0, `opposite` equal to `point`.

### RTree

```python
class RTree
```

A spatial index over boxes with ids (an R\*-tree): which entries a box meets, which are within a distance of a point or nearest it, which a ray passes through, and which pairs of boxes meet, between two trees or within one. `RTree()` is an empty tree; `RTree.from_boxes()`, `RTree.from_points()` and `RTree.from_triangles()` pack a whole set at once, and `Solid.face_tree()` gives one over a solid's faces. The tree changes in place (`RTree.insert()`, `RTree.remove()`) and stays balanced; its length is how many entries it holds.

An entry is an id and a box. **Ids are the caller's own and may repeat**: two entries may share an id, or an id and a box, and the same `(id, box)` twice is two entries, found twice. A box is `(min, max)` — two `(x, y, z)` triples — a `Box`, or 6 numbers `[minx, miny, minz, maxx, maxy, maxz]`; a point stands for a zero box. A box with a NaN or infinite coordinate, or `min` above `max` on an axis, is not a box. **Touching boxes meet**, everywhere: a box's faces count.

**Answers come in a fixed order**, so the same entries give the same answer whatever order they arrived in and however the tree was built: `RTree.search()` ids ascending, `RTree.within()` and `RTree.nearest()` by distance then id, pairs ascending. Distances are Euclidean from the point to the box, 0 inside it. **`slack` is the largest gap between two boxes that still pair**: two boxes at most `slack` apart on every axis pair, so 0 is touching. Calls on one tree must not overlap from two threads. Close it when done, or let the language's scope do it; see Lifetimes.

```python
RTree.from_boxes(items: 'Iterable[tuple[int, BoxLike]]') -> RTree
```
A tree over `(id, box)` pairs at once, packed (sort-tile-recursive): fuller and faster to query than the same entries inserted one by one, and the same tree for any order of them. The first entry whose box is not a box raises `BuildError`, by index.

```python
RTree.from_points(points: 'Iterable[Point3] | numpy.ndarray') -> RTree
```
A tree over `points`, each a zero box whose id is its index. The first point with a NaN or infinite coordinate raises `BuildError`, by index.

```python
RTree.from_triangles(positions: 'Iterable[Point3] | numpy.ndarray', triangles: 'Iterable[tuple[int, int, int]] | numpy.ndarray') -> RTree
```
A tree over a mesh's triangles in one call: `triangles` an (m, 3) sequence of indices into `positions` (an (n, 3) sequence of points), one entry per triangle, its id the triangle's index and its box its three corners' box. The first corner past the points (`triangle 1 names point 9 of 4`) or at a point with a NaN or infinite coordinate raises `BuildError`, by triangle and point; points no triangle uses are not checked.

```python
rTree.insert(id: int, box: 'BoxLike') -> None
```
Add the entry `(id, box)`, `box` a box or a point. A box that is not a box, or a point that is not finite, raises `BuildError` and leaves the tree as it was.

```python
rTree.remove(id: int, box: 'BoxLike') -> bool
```
Take out one entry equal to `(id, box)` and say whether there was one. **`remove` needs the box the entry was inserted with**, compared coordinate by coordinate (a point's is its zero box): the id alone does not find it. None found is `False`, not an error; with duplicates one goes per call. A box that is not a box raises `BuildError`.

```python
rTree.bounds: tuple[tuple[float, float, float], tuple[float, float, float]] | None  (property)
```
The union of every entry's box as `(min, max)`, or `None` for an empty tree.

```python
rTree.search(box: 'BoxLike') -> list[int]
```
The ids of every entry whose box meets `box` — touching counts — ascending, one per entry (a repeated id comes back as often as it was inserted). A box that is not a box raises `BuildError`.

```python
rTree.within(point: Point3, r: float) -> list[tuple[int, float]]
```
Every entry whose box is within `r` of `point` (0 inside the box; exactly `r` counts), as `(id, distance)` pairs by distance then id. A point not finite, or an `r` negative or NaN, raises `BuildError`.

```python
rTree.nearest(point: Point3, k: int) -> list[tuple[int, float]]
```
The `k` entries whose boxes are nearest `point`, as `(id, distance)` pairs by distance then id — the smaller ids win a tie at the `k`-th place; every entry when `k` is over the count, none for `k` 0 or an empty tree. A point not finite, or a `k` above 1,000,000, raises `BuildError`.

```python
rTree.ray(origin: Point3, direction: Point3, max_t: float = math.inf) -> list[tuple[int, float]]
```
Every entry whose box the ray `origin + t * direction`, `0 <= t <= max_t`, meets, as `(id, t)` pairs by `t` then id: `t` is where the ray enters the box, 0 when `origin` is inside it. Touching counts — a ray grazing a face or an edge, or running along one, meets the box. `t` is in units of `direction`'s length, which is not normalised; `max_t` defaults to infinity. The boxes are what is tested: for a triangle or a face the caller tests the hits' own geometry. An origin or direction not finite, a zero direction, or a `max_t` negative or NaN raises `BuildError`.

```python
rTree.overlaps(other: 'RTree', slack: float = 0.0) -> list[tuple[int, int]]
```
Every pair `(a, b)`, `a` an entry of this tree and `b` one of `other`, whose boxes are at most `slack` apart on every axis (0 by default: touching), ascending. A `slack` negative or NaN raises `BuildError`.

```python
rTree.self_overlaps(slack: float = 0.0) -> list[tuple[int, int]]
```
Every unordered pair of distinct entries at most `slack` apart on every axis, once each as `(smaller id, larger id)`, ascending — an id pairs with itself only where two entries share it. A `slack` negative or NaN raises `BuildError`.

```python
rTree.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### PolygonSet

```python
class PolygonSet
```

Any number of straight-sided polygons in the plane, each an outer ring and holes: the 2D geometry of a floor plan. The booleans (`PolygonSet.union()`, `PolygonSet.intersection()`, `PolygonSet.difference()`, `PolygonSet.union_all()`), the buffer (`PolygonSet.buffer()`, and `PolygonSet.buffer_polyline()` for lines), the measures, and the questions a layout asks over and over — where points are, whether a line or another set lies inside or touches, how far apart things are, which parts of a line a set covers. `PolygonSet()` is the empty set; its length is how many polygons it holds.

Points are `(x, y)` pairs. **A set made from rings keeps them as written** — either winding, the first corner first, nothing re-cut (`PolygonSet.cleaned()` is the one that untangles). **A set a verb makes has its rings as GEOS (and so shapely) makes them**: outer rings clockwise, holes counter-clockwise, each starting where GEOS's overlay starts it, the polygons in GEOS's order — so code ported from shapely that walks rings (numbering walls by them, say) gets the same answers. The buffer is built as GEOS builds it, corner rule for corner rule, for the same reason.

Sides are decided exactly: which side of an edge a point is, and so whether two edges cross, is never rounded; only corners where two edges cross are. **A set keeps an index for point and line questions**, built the first time one is asked, so a fixed set — a room — answers thousands of them cheaply. Sets are immutable: every verb returns a new one. Native library only for now: under Pyodide `PolygonSet` refuses in words. Close it when done, or let the language's scope do it; see Lifetimes.

```python
PolygonSet.from_rings(outer: 'Iterable[Point2]', holes: 'Iterable[Iterable[Point2]]' = ()) -> PolygonSet
```
One polygon: `outer` and its `holes`, each a sequence of `(x, y)` points, kept as written (a repeated closing point dropped). A ring of fewer than 3 points or a coordinate not finite raises `BuildError`.

```python
PolygonSet.from_polygons(polygons: 'Iterable[tuple[Iterable[Point2], Iterable[Iterable[Point2]]]]') -> PolygonSet
```
A set of `(outer, holes)` polygons, kept as written. Overlapping polygons are allowed: every verb treats the set as their union. Refusals as `PolygonSet.from_rings()`.

```python
PolygonSet.union_all(sets: 'Iterable[PolygonSet]') -> PolygonSet
```
Everything in any of `sets`, merged in one pass (shapely's `unary_union`). A single polygon comes back as it is.

```python
PolygonSet.buffer_polyline(points: 'Iterable[Point2]', distance: float, quad_segs: int = 16, join: str = 'round', mitre_limit: float = 5.0, cap: str = 'round') -> PolygonSet
```
The region within `distance` (> 0) of the polyline `points`. `join` as `PolygonSet.buffer()`; the ends `cap`ped `"round"`, `"flat"` (square across the end) or `"square"` (carried on by the distance). One point with a round cap is a disc. A distance not positive, an unknown join or cap, or a coordinate not finite raises `BuildError`.

```python
polygonSet.polygons: list[tuple[list[tuple[float, float]], list[list[tuple[float, float]]]]]  (property)
```
The polygons as `[(outer, [hole, ...]), ...]`, each ring a list of `(x, y)` with no closing point repeated.

```python
polygonSet.is_empty: bool  (property)
```
Whether the set holds no polygon.

```python
polygonSet.cleaned() -> PolygonSet
```
The set re-cut into valid polygons: crossings resolved, overlaps merged — what the rings wind round at least once. Shapely's `buffer(0)`: a simple ring keeps its first corner first.

```python
polygonSet.union(other: 'PolygonSet') -> PolygonSet
```
Everything in either set.

```python
polygonSet.intersection(other: 'PolygonSet') -> PolygonSet
```
What the two sets share.

```python
polygonSet.difference(other: 'PolygonSet') -> PolygonSet
```
This set with `other` taken away.

```python
polygonSet.symmetric_difference(other: 'PolygonSet') -> PolygonSet
```
What is in exactly one of the two.

```python
polygonSet.intersection_area(other: 'PolygonSet') -> float
```
`intersection(other).area`, without building the intersection: the cheap form of the test a layout makes most.

```python
polygonSet.difference_area(other: 'PolygonSet') -> float
```
`difference(other).area`, without building the difference.

```python
polygonSet.buffer(distance: float, quad_segs: int = 16, join: str = 'round', mitre_limit: float = 5.0) -> PolygonSet
```
The set grown by `distance` (shrunk where it is negative; 0 cleans it). Corners that open up are joined `"round"` (an arc of `quad_segs` segments a quarter turn, 16 by default), `"mitre"` (out to where the moved edges meet, squared off past `mitre_limit` times the distance) or `"bevel"`. Shrinking past a part's half-width removes it; growing past a gap closes it. An unknown join, `quad_segs` outside 1 to 1024 or a distance not finite raises `BuildError`.

```python
polygonSet.transformed(a: float, b: float, d: float, e: float, xoff: float = 0.0, yoff: float = 0.0) -> PolygonSet
```
Every corner mapped by `x' = a x + b y + xoff`, `y' = d x + e y + yoff` (shapely's `affine_transform` order), rings kept in their order.

```python
polygonSet.area: float  (property)
```
The area, holes taken off.

```python
polygonSet.perimeter: float  (property)
```
The length of every ring, holes included.

```python
polygonSet.bounds: tuple[float, float, float, float] | None  (property)
```
`(min x, min y, max x, max y)`, or `None` for the empty set.

```python
polygonSet.centroid: tuple[float, float] | None  (property)
```
The centre of area as `(x, y)`, or `None` for a set with no area.

```python
polygonSet.locate(points: 'Iterable[Point2]') -> list[int]
```
Where each of `points` is: 1 inside, 0 on the outline, -1 outside. A coordinate not finite raises `BuildError`.

```python
polygonSet.contains_point(point: 'Point2') -> bool
```
Whether `point` is strictly inside: one on the outline is not.

```python
polygonSet.contains(other: 'PolygonSet') -> bool
```
Whether `other` lies in this set: none of it outside, some of it inside. **Flush against the outline counts**, as shapely's `contains` has it; an empty set is in nothing.

```python
polygonSet.intersects(other: 'PolygonSet') -> bool
```
Whether the two sets share any point, outlines included.

```python
polygonSet.contains_polyline(points: 'Iterable[Point2]') -> bool
```
Whether the polyline `points` lies in the set: none of it outside, some of it strictly inside — one lying wholly along the outline is not.

```python
polygonSet.intersects_polyline(points: 'Iterable[Point2]') -> bool
```
Whether the polyline `points` meets the set anywhere, outline included.

```python
polygonSet.distance(other: 'PolygonSet') -> float
```
The least distance between the two sets, 0 where they meet.

```python
polygonSet.distance_to_polyline(points: 'Iterable[Point2]') -> float
```
The least distance to the polyline `points`, 0 where they meet; one point is a polyline too.

```python
polygonSet.distance_to_point(point: 'Point2') -> float
```
The least distance to `point`, 0 inside or on the set.

```python
polygonSet.boundary_distance(point: 'Point2') -> float
```
The least distance from the set's outline to `point`, inside or out.

```python
PolygonSet.from_profile(profile: 'Profile', tolerance: 'float | None' = None) -> PolygonSet
```
A `Profile` flattened to a set: every arc and free-form side walked in steps that keep it within `tolerance` (`None`: the profile's effective tolerance) — the outline `Profile.polylines()` draws — its outer loop and holes kept as they run. A loop that does not close, or a tolerance that is not positive, raises `BuildError`.

```python
polygonSet.to_profiles(arc_tolerance: 'float | None' = None) -> list[Profile]
```
Each polygon as a straight-sided `Profile` with its holes — the outer loop counter-clockwise, holes clockwise — ready to extrude, revolve or combine exactly: a floor plan's walls, say.

```python
polygonSet.clip_polyline(points: 'Iterable[Point2]') -> list[list[tuple[float, float]]]
```
The parts of the polyline `points` that lie in the set, outline included, as polylines in the line's own order.

```python
polygonSet.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### Morph

```python
class Morph
```

A space morph, as Rhino's `Rhino.Geometry.Morphs`: a map of space applied to points, a triangle mesh, a `NurbsCurve`, a `NurbsSurface` or a `Solid`. Eight kinds, each made by its own constructor: twist, bend, taper, stretch, flow (from one curve to another), splop (a plane onto a surface point), sporph (one surface onto another) and maelstrom. `with_options` gives a copy with Rhino's `Tolerance`, `QuickPreview` and `PreserveStructure`.

**Points and mesh vertices map exactly.** Without quick preview a mesh's edges are split first wherever the morphed midpoint strays from the morphed chord by more than the tolerance, so the mesh follows the bend. **Curves, surfaces and a solid's faces are refitted** as cubic NURBS over their own parameters within the tolerance; the result's `fit_error` is the deviation reached. A solid's trims keep their meaning, and two faces refitted apart meet within twice the deviation, recorded as their edges' tolerance. **The result is exact only where the morph moves the object affinely** — a limited twist or taper beyond its axis, a stretch inside one of its pieces, a straight bend past its spine, a maelstrom inside or outside its radii — and `fit_error` is then 0. Bad input raises `BuildError`, each refusal naming its call (`morph_twist: ...`). It never changes once made; see Lifetimes.

```python
Morph.twist(start: 'Point3', end: 'Point3', angle: float, infinite: bool = False) -> Morph
```
Space turned about the axis `start -> end` by 0 at `start` and `angle` radians at `end` (right-handed about the axis), in proportion between. `infinite` keeps turning past both ends; otherwise space before `start` stays and space past `end` turns rigidly by the whole angle.

```python
Morph.bend(start: 'Point3', end: 'Point3', point: 'Point3', angle: float = 0.0, straight: bool = True, symmetric: bool = False) -> Morph
```
The spine `start -> end` laid on a circle tangent to it at `start`, keeping its length: through `point` (`angle` 0), or toward it by `angle` radians over the spine. `straight` (the default) runs space past the spine's end on straight along the bent end's tangent, otherwise it keeps bending round the circle; `symmetric` bends space behind `start` the mirror way, otherwise it stays.

```python
Morph.taper(start: 'Point3', end: 'Point3', start_radius: float, end_radius: float, flat: 'Point3 | None' = None, infinite: bool = False) -> Morph
```
Space across the axis `start -> end` scaled from 1 at `start` to `end_radius / start_radius` at `end`, linearly between. `flat`, a direction across the axis, scales that direction only; none tapers round. `infinite` keeps tapering past both ends; otherwise space before `start` stays and space past `end` takes the end's factor.

```python
Morph.stretch(start: 'Point3', end: 'Point3', new_length: float) -> Morph
```
The span `start -> end` stretched (or squeezed) along it to `new_length`; space before `start` stays, space past `end` moves with it. Each of the three pieces is affine, so a body inside one is mapped exactly.

```python
Morph.flow(source: 'NurbsCurve', target: 'NurbsCurve', prevent_stretching: bool = False) -> Morph
```
Space along `source` carried to `target`: a point's nearest point on `source` and its offset there, in `source`'s rotation-minimising frame, are laid at the matching place on `target` in its frame — by the fraction of length, or with `prevent_stretching` by length itself (space past `target`'s end then runs on along its end tangent). Reverse a curve first to flow the other way.

```python
Morph.splop(plane: 'Frame | Sequence[float]', surface: 'NurbsSurface', u: float, v: float, scale: float = 1.0, angle: float = 0.0) -> Morph
```
The neighbourhood of `plane` laid on `surface` at its parameters `(u, v)`, turned by `angle` radians about the plane's normal and scaled by `scale`: the origin lands on the surface point, the plane's x axis along the surface's u direction, lengths in the plane become lengths along the surface to first order, and height above the plane height along the surface's normal.

```python
Morph.sporph(source: 'NurbsSurface', target: 'NurbsSurface') -> Morph
```
Space near `source` carried to `target`: a point's nearest point on `source` and its height along the normal there are laid at the same normalised parameters on `target`, at that height along its normal.

```python
Morph.maelstrom(plane: 'Frame | Sequence[float]', radius0: float, radius1: float, angle: float) -> Morph
```
Space turned about `plane`'s normal through its origin, by `angle` radians within `radius0` of that axis, fading linearly to none at `radius1`.

```python
morph.with_options(tolerance: 'float | None' = None, quick_preview: bool = False, preserve_structure: bool = False) -> Morph
```
A copy with Rhino's options: `tolerance`, how far a refit or a mesh's chord may stray from the true morph (`None` or 0: a share of each object's size); `quick_preview`, a mesh's vertices moved and no edge split, curves, surfaces and solids moved by their control points; `preserve_structure`, NURBS moved by their control points only, degrees and knots kept (meshes and points unaffected).

```python
morph.kind: str  (property)
```
The kind, as Rhino names it: `"twist"`, `"bend"`, `"taper"`, `"stretch"`, `"flow"`, `"splop"`, `"sporph"` or `"maelstrom"`.

```python
morph.point(p: 'Point3') -> tuple[float, float, float]
```
`p` morphed, exactly.

```python
morph.points(points: 'Iterable[Point3]') -> list[tuple[float, float, float]]
```
Every point of `points` morphed, exactly, in one call.

```python
morph.mesh(positions: 'Iterable[Point3]', triangles: 'Iterable[Sequence[int]]') -> tuple[list[tuple[float, float, float]], list[tuple[int, int, int]]]
```
A triangle mesh morphed: its positions and triangles. Without quick preview the vertices are the input's, then the midpoints of the edges split; with it, the input's vertices moved and the same triangles. An index past the vertices or a position that is not finite raises `BuildError`.

```python
morph.curve(curve: 'NurbsCurve') -> NurbsCurve
```
`curve` morphed: a new curve whose `fit_error` is its deviation from the true morph, 0 where exact.

```python
morph.surface(surface: 'NurbsSurface') -> NurbsSurface
```
`surface` morphed over its own domain: a new surface whose `fit_error` is its deviation, 0 where exact.

```python
morph.solid(solid: 'Solid') -> Solid
```
`solid` morphed, colours and name kept: a new solid whose `fit_error` is its deviation, 0 where the morph moved the whole body affinely.

```python
morph.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### Interpolator

```python
class Interpolator
```

A list of samples read at a fractional index, as Rhino's `Interpolator`: animation keys, a value along a pattern, a smoothed profile of measurements. `Interpolator(samples, cyclic)` takes numbers, or equal-length sequences of numbers — 2D or 3D points, or vectors of any dimension; samples of unequal lengths are refused before the call. Its length is how many samples it holds.

**`t` is a fractional sample index**: `t = 2` is sample 2, `t = 2.5` halfway between samples 2 and 3. **An open list clamps** `t` to `[0, length - 1]` and stops on its first and last samples, an end sample standing in for its missing neighbour; **a cyclic list wraps** `t` with period `length` (`t = length` is sample 0, `t = -0.5` halfway between the last sample and the first).

The five modes are Paul Bourke's formulas, in the notation `mu` the fraction past sample `i` and `y0 ... y3` the samples at `i - 1 ... i + 2`; every mode returns the sample itself at a whole `t`. **A dimension-1 interpolator answers numbers, others tuples**, each component read on its own (every mode is a fixed linear combination of at most four samples). A sample that is NaN or infinite, no samples at all, or a `t` that is NaN or infinite raises `BuildError`; a mode name not among the five is refused before the call. It never changes once made. Close it when done, or let the language's scope do it; see Lifetimes.

```python
interpolator.dimension: int  (property)
```
How many numbers a sample holds: 1 answers numbers, more answers tuples.

```python
interpolator.cyclic: bool  (property)
```
Whether `t` wraps round the list (`True`) or is clamped to its ends (`False`).

```python
interpolator.at(t: float, mode: str = 'linear') -> float | tuple[float, ...]
```
The value at the fractional index `t` by `mode` — `"nearest"`, `"linear"` (the default), `"cosine"`, `"cubic"` or `"catmull_rom"`. A `t` that is NaN or infinite raises `BuildError`.

```python
interpolator.sample(ts: 'Iterable[float]', mode: str = 'linear') -> list[float | tuple[float, ...]]
```
The values at every `t` of `ts` by `mode`, as `Interpolator.at()` reads each, in one call. A value of `t` that is NaN or infinite (by its index), or more than 1,000,000 of them, raises `BuildError`.

```python
interpolator.nearest(t: float) -> float | tuple[float, ...]
```
The sample at `floor(t + 1/2)` — a half rounds up — after the clamp or wrap.

```python
interpolator.linear(t: float) -> float | tuple[float, ...]
```
Straight between the samples either side of `t`: `y1 + (y2 - y1) mu`.

```python
interpolator.cosine(t: float) -> float | tuple[float, ...]
```
Linear at `(1 - cos(pi mu)) / 2` instead of `mu`: an ease, flat at every sample.

```python
interpolator.cubic(t: float) -> float | tuple[float, ...]
```
Bourke's cubic over the four samples about `t`: `a0 mu^3 + a1 mu^2 + a2 mu + y1` with `a0 = y3 - y2 - y0 + y1`, `a1 = y0 - y1 - a0`, `a2 = y2 - y0`. Through every sample, but not C1, and it does not reproduce a straight ramp.

```python
interpolator.catmull_rom(t: float) -> float | tuple[float, ...]
```
The Catmull-Rom spline over the four samples about `t`: through every sample, C1, its tangent at each `(y2 - y0) / 2`. It reproduces straight ramps and parabolas sampled at whole `t`.

```python
interpolator.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### PartEvaluation

```python
class PartEvaluation(NamedTuple)
```

A part document evaluated: what `evaluate_part` answers. `bodies` lists its bodies, each a `PartBody` with its solids — each a `Solid` of the caller's own that outlives the evaluation — in the part's order. `json` is the evaluation as JSON text: `{"bodies": [{"name", "solids": n}], "connectors": [{"name", "frame"}], "joints": [{"child", "type", "frame", "range"}], "params": {name: value}, "meta": {app: data}, "errors": [{"id", "state", "message"}]}`. A frame is 12 numbers (origin, x, y, z axes) or null; a connector's is its first member's. A joint's `type` is `revolute` where the part gives none, its `range` in radians for an angle and the part's length unit for a travel. A known param that does not evaluate is missing from `params` and listed in `errors`.

### PartBody

```python
class PartBody(NamedTuple)
```

A body of a `PartEvaluation`: its `name` (an included part's bodies prefixed `prefix/`) and its `solids` (and sheets), each a `Solid` of the caller's own.

### PartConnector

```python
class PartConnector(NamedTuple)
```

A connector of a `PartEvaluation`, as a named tuple: its `name` and its first member's `frame`, 12 numbers (origin, x, y, z axes), or `None` for a connector with no frame.

### PartJoint

```python
class PartJoint(NamedTuple)
```

A joint of a `PartEvaluation`, as a named tuple: its `child` body's name, its `type` (`revolute`, `prismatic`, `fixed`, ...; `revolute` where the part gives none), its `frame` (12 numbers, or `None`) and its `range` (radians for an angle, the part's length unit for a travel; empty for none).

### Expression

```python
class Expression
```

A text in the kernel's expression language — the one a document's parameters and a sketch's dimensions are written in — parsed once and evaluated against many environments: `Expression("u * 44.45 mm + base")` evaluated against `{"u": 2, "base": 100}` is `188.9`. An `=` in front is optional. **Lengths are read in the parse's unit** (`"mm"` by default; `"cm"`, `"m"`, `"in"`, `"ft"`): `"1 m"` is `1000` in mm and `1` in m.

**Values go in and come out as JSON text**: numbers in the parse's length unit, angles in radians, other quantities in base units. An environment's numbers are free (they count as lengths in the unit), its strings only text, its objects records, and `null` a name or field that is absent; a path `rack.kw` walks records and maps over lists (`{"racks": [{"kw": 40}, {"kw": 12}]}` makes `racks.kw` the list `[40, 12]`).

**Every failure carries its place**: a `ExpressionError`, with the character span (not bytes) of the token or name it is about, or none where it is about no one place (`division by zero`, an environment that is not a JSON object). An expression never changes after it is parsed and may be shared between threads. Close it when done, or let the language's scope do it; see Lifetimes.

```python
Expression.parse(text: str, unit: str = 'mm') -> Expression
```
`text` parsed with lengths in `unit` (`"mm"` by default) — the same as the constructor `Expression(text, unit)`. A text that does not parse, or an unknown unit, raises `BuildError` with the span of where the parse stopped (`expression_parse: expected a value, found `*``, at 4..5 of `1 + * 2`).

```python
expression.evaluate(env: 'str | Mapping[str, object] | None' = None) -> str
```
The value against `env` — the JSON text of an object, or nothing for none — as JSON text. An unknown name or field raises `BuildError` with the span of where the text first reads it (`expression_evaluate: unknown name `b``); an `env` that is not a JSON object and the language's own refusals (`division by zero`) carry no span.

`env` may also be a mapping, written as JSON.

```python
expression.names() -> list[str]
```
The names the expression reads — bare names and paths' heads (`rack` of `rack.kw`) — each once, in the order the text first reads them: what an environment must hold.

```python
expression.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### ExpressionError

```python
class ExpressionError(BuildError)
```

An `Expression` refused: the library's words (`expression_parse: ...`, `expression_evaluate: ...`) and the place in the text it is about. It is a `BuildError`, so a handler for that catches it too.

```python
expressionError.start  (attribute)
```
Where the token or name begins, as a character (Unicode scalar, not byte or UTF-16) index into the text; `None` where the error has no place.

```python
expressionError.end  (attribute)
```
Where it ends, exclusive: `start == end` at the end of the text; `None` where the error has no place.

```python
expressionError.span: tuple[int, int] | None  (property)
```
`(start, end)` together, or `None` where the error has no place.

### Animation

```python
class Animation
```

Keyframe tracks over named targets: what moves, turns, scales, shows, tints or ghosts, and when. A host plays it by asking, at a time `t` in seconds, for each target's `Animation.placement_at()` (a 4x4 matrix) and each track's `Animation.value_at()`. `Animation()` makes an empty one; tracks are added with `Animation.add_track()` or one of the channel helpers.

A track drives one **channel** of one **target** — any non-empty name: a part, a node, a light — through `keys`, `(time, value)` pairs with times in seconds, strictly increasing. There are nine channels, each with its own kind of key value. A `"translate"` key carries an offset `(x, y, z)`. A `"rotate"` key carries an angle in radians about the track's axis through its pivot (right-handed; see `Animation.set_pivot()`). A `"scale"` key carries factors `(sx, sy, sz)` about the track's pivot. A `"visible"` key carries a number, shown when above 0.5, and a `"ghost"` key one, ghosted when above 0.5; both always hold, as `"nearest"`. A `"colour"` key carries `(r, g, b)`. A `"value"` key carries any number, or a list of numbers of any length — a dial, a gauge, a host's own signal. An `"eye"` key carries the point a camera stands at `(x, y, z)`, and a `"look"` key the point it looks at.

**A camera** is an `"eye"` and a `"look"` track on one target — any name; `"camera"` reads well. `Animation.camera_at()` answers its pose at a time, and `Animation.camera_path()` keys a fly-through along a curve. The View plays a camera with no binding: it stands its own camera at the eye, looking at the look point, and keeps its up axis.

**The mode reads between keys**, as the `Interpolator`'s five: `"nearest"` holds the latest key at or before `t` (a key at 2 takes effect at 2), `"linear"` (the default), `"cosine"` (linear on a cosine ease), `"cubic"` (Bourke's cubic on the four keys about `t` at the segment's fraction — the sampled-curve form; prefer Catmull-Rom for uneven keys) and `"catmull_rom"` (the non-uniform Hermite: C1, its tangents in value per second; evenly spaced keys equal the interpolator's). Before the first key a track reads its first value, after the last its last; one key is a constant. **A track's duration** is its last key time, and the animation's is the latest over all its tracks (0 with none).

**A target's placement** is its scales, then its rotates, then its translates, applied in that order, composed `T_n ... T_1 * R_m ... R_1 * S_k ... S_1` (the first added of each kind applied first), a rotate as `Tr(p) * Rot(axis, angle) * Tr(-p)` and a scale as `Tr(p) * diag(s) * Tr(-p)` about its pivot `p`. A target with no placement track answers the identity. Targets are numbered in order of first appearance. The View plays an animation on its timeline (`View.play_animation`).

A track the kernel refuses — an empty target, no keys, a time that is negative, NaN or not increasing, a value that is NaN or infinite, a dimension the channel does not take, a `value` track of dimension 0, more than 1,000,000 keys — raises `BuildError` and leaves the animation unchanged. A channel or mode name not among those above, or keys whose values differ in length, raises `ValueError` before the call, and leaves it unchanged too. Close it when done, or let the language's scope do it; see Lifetimes.

```python
animation.add_track(target: str, channel: str, keys: 'Iterable[tuple[float, float | Sequence[float]]]', mode: str = 'linear') -> int
```
Add a track driving `channel` of `target` through `keys` by `mode` (`"linear"` by default) and return its index, counting from 0 in the order added. A value that is a number is dimension 1; the values of one track all have the same length. A refusal raises `BuildError`, with the call's name in front (`animation_add_track: times must increase: key 2 at 1 after 1.5`).

```python
animation.translate(target: str, keys: 'Iterable[tuple[float, Sequence[float]]]', mode: str = 'linear') -> int
```
A translate track: keys `(time, (x, y, z))`, an offset in model units.

```python
animation.rotate(target: str, keys: 'Iterable[tuple[float, float]]', pivot: 'Sequence[float]' = (0.0, 0.0, 0.0), axis: 'Sequence[float]' = (0.0, 0.0, 1.0), mode: str = 'linear') -> int
```
A rotate track: keys `(time, radians)`, about `axis` (+Z by default, any non-zero vector, taken as a direction) through `pivot` (the origin by default), right-handed. A `pivot` or `axis` that is not three numbers raises `ValueError`; one with an entry that is NaN or infinite, or an axis too short to point anywhere, raises `BuildError`. Either adds no track.

```python
animation.scale(target: str, keys: 'Iterable[tuple[float, Sequence[float]]]', pivot: 'Sequence[float]' = (0.0, 0.0, 0.0), mode: str = 'linear') -> int
```
A scale track: keys `(time, (sx, sy, sz))`, about `pivot` (the origin by default). A `pivot` that is not three numbers raises `ValueError`; one with an entry that is NaN or infinite raises `BuildError`. Either adds no track.

```python
animation.visible(target: str, keys: 'Iterable[tuple[float, float]]') -> int
```
A visibility track: keys `(time, number)`, shown when above 0.5. Always read as `"nearest"`.

```python
animation.colour(target: str, keys: 'Iterable[tuple[float, Sequence[float]]]', mode: str = 'linear') -> int
```
A colour track: keys `(time, (r, g, b))`.

```python
animation.ghost(target: str, keys: 'Iterable[tuple[float, float]]') -> int
```
A ghost track — a part shown faded, as a host draws one: keys `(time, number)`, ghosted when above 0.5. Always read as `"nearest"`.

```python
animation.value(target: str, keys: 'Iterable[tuple[float, float | Sequence[float]]]', mode: str = 'linear') -> int
```
A free value track: keys `(time, number)` or `(time, numbers)` of any length, the same for every key.

```python
animation.eye(target: str, keys: 'Iterable[tuple[float, Sequence[float]]]', mode: str = 'linear') -> int
```
An eye track, where a camera stands: keys `(time, (x, y, z))`.

```python
animation.look(target: str, keys: 'Iterable[tuple[float, Sequence[float]]]', mode: str = 'linear') -> int
```
A look track, the point a camera looks at: keys `(time, (x, y, z))`. One key holds the camera on a fixed point.

```python
animation.camera_at(t: float) -> tuple[tuple[float, float, float], tuple[float, float, float]] | None
```
The camera at time `t`: its eye and the point it looks at, two points of three numbers, or nothing when no target keys both an `"eye"` and a `"look"` track. The camera is the first target, in order of appearance, that keys both, each read from its last track of that channel. A `t` that is NaN or infinite raises `BuildError`.

Answers `((ex, ey, ez), (lx, ly, lz))`, or `None`.

```python
animation.camera_path(target: str, curve: 'NurbsCurve', start: float, end: float, count: int, look_ahead: float = 0.0, mode: str = 'linear') -> int
```
Key a camera along `curve` (a `NurbsCurve`) from `start` to `end` seconds on `target`: an `"eye"` track of `count` keys at even fractions of the curve's length, so the camera moves at a constant speed, read by `mode` (`"linear"` by default). With a `look_ahead` above 0 — a fraction of the length, at most 1 — a `"look"` track too, at the point that far ahead: around again on a closed curve, on along the end tangent past an open curve's end. With 0 (the default) only the eye: add a `Animation.look()` track yourself (one key holds the camera on a point). Returns the eye track's index; the look track, when added, is the next. Fewer than 2 keys, a start that is negative, an end not after the start, a `look_ahead` outside 0 to 1, or a curve of no length raises `BuildError` (`animation_add_camera_path: the end 1 is not after the start 2`), and adds no track.

```python
animation.set_pivot(track: int, pivot: 'Sequence[float]', axis: 'Sequence[float]' = (0.0, 0.0, 1.0)) -> None
```
Set the pivot and axis (three numbers each; the axis +Z unless given) of the rotate or scale track `track`. A pivot or axis that is not three numbers raises `ValueError`. Any other kind of track, an entry that is NaN or infinite, or a rotate axis too short to point anywhere, raises `BuildError`.

```python
animation.duration: float  (property)
```
The latest key time over all tracks, in seconds; 0 with no tracks.

```python
animation.targets: list[str]  (property)
```
The target names, in order of first appearance. The index of a name is the index `Animation.placement_at()` takes.

```python
animation.track(i: int) -> AnimationTrack
```
Track `i`, as it was added, as an `AnimationTrack`: its `target`, `channel` and `mode` names (the mode as asked, though `visible` and `ghost` evaluate as `"nearest"`), the key `times`, the key `values` (`dimension` numbers a key), the `dimension`, and the `pivot` and `axis` (the origin and +Z unless set). An `i` that is not below the track count raises `BuildError`.

`len(animation)` is the track count.

```python
animation.value_at(track: int, t: float) -> float | tuple[float, ...]
```
The value of track `track` at time `t`, by its mode: `dimension` numbers. A `t` that is NaN or infinite, or a `track` out of range, raises `BuildError`.

A float at dimension 1, else a tuple of `dimension` floats.

```python
animation.values_at(t: float) -> list[float | tuple[float, ...]]
```
The value of every track at time `t`, in track order, each shaped as `Animation.value_at()`'s; an empty list with no tracks. A `t` that is NaN or infinite raises `BuildError`.

```python
animation.placement_at(target: 'str | int', t: float) -> tuple[tuple[float, ...], ...]
```
The placement of `target` — its name, or its index in `Animation.targets` — at time `t`, as a 4x4 matrix in the View's `set_placement` layout: four columns of four numbers, `m[col][row]`, the translation in the fourth column. A name that is not a target raises `ValueError`; an index out of range, or a `t` that is NaN or infinite, raises `BuildError`.

```python
animation.clone() -> Animation
```
An independent copy: tracks added to either never reach the other.

```python
animation.close() -> None
```
Free this handle now. A second call does nothing; any other call after it raises `BuildError`. Leaving the scope that owns it does the same.

### AnimationTrack

```python
class AnimationTrack
```

One track of an `Animation`, read back as it was given by `Animation.track()`: a plain record, equal to another by value, that holds no handle and needs no closing.

```python
animationTrack.target  (attribute)
```
The name of the target it drives.

```python
animationTrack.channel  (attribute)
```
The channel's name: `"translate"`, `"rotate"`, `"scale"`, `"visible"`, `"colour"`, `"ghost"`, `"value"`, `"eye"` or `"look"`.

```python
animationTrack.mode  (attribute)
```
The mode's name, as it was asked. A `visible` or `ghost` track reads as `"nearest"` whatever it says.

```python
animationTrack.times  (attribute)
```
The key times, in seconds, increasing.

```python
animationTrack.values  (attribute)
```
The key values: numbers at dimension 1, `dimension` numbers a key.

Floats at dimension 1, else one tuple a key.

```python
animationTrack.dimension  (attribute)
```
How many numbers a key's value holds.

```python
animationTrack.pivot  (attribute)
```
The pivot a rotate or scale works about: the origin unless set. Any track has one.

```python
animationTrack.axis  (attribute)
```
The axis a rotate turns about: +Z unless set. Any track has one.

### Document

```python
class Document
```

A model as data: a graph of nodes (`profile.rect`, `solid.extrude`, `measure.mass`, ...), each a blacksmith verb reading other nodes by id, with named parameters that any number can be an `"=expression"` of, evaluated incrementally, and edited by ops that are undoable and branch. The whole thing — nodes, parameters, history, branches — saves as JSON text (the `cadaclysm-blacksmith` format, version 7) and loads back to the same document. A file of version 6 or before, whose angles were degrees, is migrated to radians as it loads.

A node has a kind, which names the verb and its inputs, and fields: a number, an `"=expression"` over the parameters and other nodes' values, or the id of another node to read. An expression holds numbers with units (`3 mm`, `45 deg`; an angle is radians, so `45 deg` is pi/4, `sin`, `cos` and `tan` read radians, the inverse functions return them, `deg(45)` turns degrees into radians and `a / 1 deg` gives an angle `a` as a number of degrees), lists (`[1, 2, 3 mm]`, `range(0, 360, 60)`, `item`, `slice`, `merge`, `flatten`, `reverse`, `len`, `polar`, `zip`), comparisons, `and`, `or`, `not` and `if(c, a, b)`; arithmetic maps over lists item by item, the shorter padded with its last item. A node given a list where a field takes one number runs once per item and gives the list of its results (`"lacing": "cross"` takes every combination); a `value` node holds one expression for others to read by its id (`"=v1"`). Every edit is an op — `add`, `set`, `remove`, `rename` or `param` — and one op is one commit. A refused op raises `BuildError` with the reason, and the document is unchanged.

The nodes are brought up to date when you read one: only the nodes an edit made stale are evaluated again, and a node that fails is reported by `errors` while the nodes that do not read it still answer. A node's result comes out as the language's own type: a `Solid`, a `Profile`, a `NurbsCurve`, a `Subd`, or a plain value.

**The web build's history.** The kernel wasm module carries the same document, and also a JavaScript-only history binding, `cadaclysm_blacksmith_history_*`, over the same commits and branches for a page that shows a timeline. It is not part of this page's wrapper surface: for now the Python members below are the history surface.

Close it when done, or let the language's scope do it; see Lifetimes. One thread at a time.

```python
Document.load(text: str) -> Document
```
The document that `save` wrote as text: its nodes, parameters, history and branches.

```python
Document.open(path: FilePath) -> Document
```
The document saved in the file at a path.

```python
Document.kinds() -> list[dict[str, Any]]
```
Every node kind the library knows, one record a kind: its `name`, `inputs`, `output`, `cost` and `help`. Needs no document.

```python
Document.new_bim(units: str = 'mm') -> Document
```
An empty building document: the blacksmith kinds and the `bim.*` ones (levels, layered walls and their joins, doors, windows, floors), holding a `bim.project` node whose random guid seeds every IFC GlobalId it exports.

```python
Document.load_bim(text: str) -> Document
```
A building document that `save` wrote as text, opened with the `bim.*` kinds.

```python
Document.open_bim(path: FilePath) -> Document
```
The building document saved in the file at a path.

```python
Document.bim_kinds() -> list[dict[str, Any]]
```
Every node kind a building document knows, the blacksmith's and the `bim.*` ones, as `kinds` lists them. Needs no document.

```python
Document.parts_catalog(directory: FilePath) -> None
```
Loads the parts catalogue (a directory of family files and their index) that `parts.catalog` nodes build their parts from: servos, bars, brackets, bearings, pulleys. Replaces the one loaded before.

```python
Document.new_parts() -> Document
```
An empty bench document, in millimetres: the blacksmith kinds, the `assembly.*` ones among them, and `parts.catalog`, a catalogue part by its entry and parameters.

```python
Document.load_parts(text: str) -> Document
```
A bench document that `save` wrote as text (the robot bench's file), opened with the `parts.*` kinds. A file that is not a document raises `BuildError` saying so.

```python
Document.open_parts(path: FilePath) -> Document
```
The bench document saved in the file at a path.

```python
Document.parts_kinds() -> list[dict[str, Any]]
```
Every node kind a bench document knows, the blacksmith's and the `parts.*` ones, as `kinds` lists them. Needs no document.

```python
document.export_ifc(path: 'FilePath | None' = None, *, schema='IFC4', geometry='parametric', timestamp=None, name='') -> str
```
The building as IFC text, IFC4 or IFC2x3, its geometry parametric (the design intent: extruded outlines, openings voiding their walls) or exact (the evaluated bodies, openings already cut); with a path, also written to that file. The time stamp defaults to now. A document that cannot be written in full raises `BuildError` with every reason at once, one a line, each on its node, and nothing is written.

```python
document.sheet_svg(sheet: str, path: 'FilePath | None' = None) -> str
```
A sheet (a `bim.sheet` node, by id) as SVG text sized in paper millimetres — its frame, title block, and the plans, sections, elevations, schedules and 3D views placed on it (a 3D view is drawn as its visible lines; a picture-style one, which only the web editor renders, as a box reading "3D view not rendered") — evaluating the document first; with a path, also written to that file. A node that is not a sheet raises `BuildError`.

```python
document.sheet_pdf(sheet: str, path: 'FilePath | None' = None) -> bytes
```
A sheet (a `bim.sheet` node, by id) as a one-page PDF the size of its paper, with a bookmark naming it — its frame, title block, and the plans, sections, elevations, schedules and 3D views placed on it (a 3D view is drawn as its visible lines; a picture-style one, which only the web editor renders, as a box reading "3D view not rendered") — evaluating the document first; with a path, also written to that file. A node that is not a sheet raises `BuildError`.

```python
document.sheets_pdf(sheets: 'Sequence[str]', path: 'FilePath | None' = None) -> bytes
```
Several sheets (ids) as one PDF: a page each in the order given, each its paper's size, a bookmark a page, a 3D view drawn as its visible lines (a picture-style one, which only the web editor renders, as a box reading "3D view not rendered"); with a path, also written to that file. An empty list, or a node that is not a sheet, raises `BuildError`.

```python
document.save(path: 'FilePath | None' = None) -> str
```
The document as JSON text; with a path, also written to that file.

```python
document.apply(op: 'str | dict[str, Any]', message: 'str | None' = None) -> dict[str, Any]
```
Applies one op, given as a JSON record or its text (`{"op": "add", "node": {...}}`, `set`, `remove`, `rename`, `param`, `param_rename`), and records it as one commit with an optional message. `{"op": "param_rename", "from": "w", "to": "width"}` renames a parameter and every reference to it — node fields, other parameters, configurations — recorded as the plain ops that do it, so one undo puts every text back. Answers the changed set: the ids added, changed and removed, and the parameter names touched.

```python
document.add(kind: str) -> str
```
A new node of a kind with its fields, one commit. Its id is made up unless the call gives one; the id is returned.

```python
document.add_solid(solid: 'Solid', sheet: bool = False) -> str
```
A node holding a solid the caller already has — made in code or read from a file — for other nodes to read like any built one: a `solid.body` node (a `sheet.body` one for a sheet) carrying the kernel's own B-rep (`Solid.document_body()`), in the document's units, inside the saved file, which gives back exactly that body. Edges and faces are referenced on it as on any node, and replacing its body later finds them again by geometry. Its colours are kept — the solid's, each face's and each edge's — its name is not. The new id is returned.

```python
document.add_profile(profile: 'Profile') -> str
```
A `profile.path` node holding a `Profile` exactly (`Profile.document_path()`: arcs and NURBS as they are, holes included, its colour kept), in the document's units. The new id is returned.

```python
document.add_selection(name: str, body: str, query: 'Query | dict[str, Any] | str') -> str
```
A named selection: a `selection` node, its id the name given, holding a query of faces, edges or vertices (a `Query`, or its JSON) on a body node. Any face, edge or vertex field of a later feature — a fillet's edges, a chamfer's, the faces a move takes — written as the name (`"edges": "rim"`) takes the query, resolved afresh on that feature's own solid each time it evaluates, so one selection feeds several features and follows edits made upstream; the feature's solid must be the body or built from it. The query's numbers may be unit literals or expressions (`"=pick"`). A selection the feature gets nothing from, one of the wrong entity, an unknown name, a body the feature's solid is not built from and a cycle are each refused by name, the selection's name in the message. Saved in the file, undone and redone, read by configurations, followed by `replace` and `param_rename`. The name is returned.

`add_selection(name, body, query)`: `query` a `Query` (`Query.edges().of(Query.faces().planar().facing(Z)).linear()`), its dict or its JSON text. A `Query` may also be given straight to any field of `add` or `set`.

```python
document.selection(name: str) -> list[int]
```
What a named selection picks on its body: the indices of its faces, edges or vertices, ascending — what a feature naming it gets on that body — for display or debugging; empty where it picks none. Evaluates first. raises `BuildError` for a node with no value.

```python
document.add_table(name: str, columns: 'Mapping[str, Any] | Iterable[tuple[str, Any]]', *, solids=None, rows=None, body=None, title='', group=False, sort='') -> str
```
A custom table: a `table` node, its id the name given — a list the model fills and refills on every rebuild: a cut list, a hole table, part weights, an order list. Its rows are the solids of a list of nodes, or the faces, edges or vertices a query or a named selection picks on a body (a selection's own body when no body is given). Its columns, in order, each a name and an expression evaluated per row (`"=diameter"`, `"=length + kerf"`), a number or text: an expression reads the row's values — `row` (from 1), `index`, `kind`, `center`; a solid's `volume`, `area`, `mass` (by its part material or density, kg), `density`, `material`, `name`, `props`, `size`, and `length`, `width`, `thickness` (its oriented box's sides, longest first); a face's `area`, `normal`, `radius`, `diameter`, `axis`, `depth`; an edge's `length`, `start`, `end`, `direction`, `radius`, `diameter`; a vertex's `position` — beside the document's parameters, none of which may share a row value's name. Grouped, identical rows are merged and counted in a last `qty` column; sorted, the rows follow a column (numbers by value, text by its characters). A cell that cannot be measured fails the node by column, row and entity (`` `columns`: `diameter`: row 1 (face 4): a plane face has no `diameter` ``); an unknown name, a shadowing parameter and an unknown selection are refused when it is written. The name is returned.

`add_table(name, columns, solids=None, rows=None, body=None, title="", group=False, sort="")`: `columns` a dict (or name/expression pairs) in order; `rows` a selection's name or a `Query`.

```python
document.table(name: str) -> Table
```
A custom table as the model filled it: its title, its column names (`qty` last where grouped) and its rows, one cell per column — a number in document units (lengths in its unit, angles in radians, masses in kg), text, true/false, or a point. Evaluates first. raises `BuildError` for a node with no value or one that is no table.

A `Table` (`title`, `columns`, `rows` as tuples; `records()` the rows as dicts, `column(name)` one column).

```python
document.table_csv(name: str) -> str
```
A custom table as CSV (RFC 4180): the column names, then a line per row, each line ended CRLF, a cell holding a comma, a quote or a line break quoted; numbers in document units, a point as its numbers between spaces. Evaluates first. raises `BuildError` for a node with no value or one that is no table.

```python
document.set(id: str) -> dict[str, Any]
```
Sets fields of a node, one commit; answers the changed set.

```python
document.remove(id: str, cascade: bool = False, message: 'str | None' = None) -> dict[str, Any]
```
Removes a node. Refused while another node reads it, unless `cascade` takes those readers with it.

```python
document.rename(id: str, name: 'str | None', message: 'str | None' = None) -> dict[str, Any]
```
Gives a node a display name; none clears it.

```python
document.params: MutableMapping[str, Any]  (property)
```
The parameters, name to value (a number, or an `"=expression"`), as a mutable mapping. Assigning one is a `param` op, one commit; deleting one removes it.

```python
document.batch(message: 'str | None' = None) -> Iterator[None]
```
Ops applied live inside the block are recorded as one commit with the block's message. An error inside rolls every op of the batch back and is passed on.

```python
document.preview() -> Iterator[None]
```
Ops applied inside the block evaluate but are never recorded, and are taken back on leaving, normally or by an error: a drag, a what-if.

```python
document.undo() -> bool
```
Takes back the head commit. False when there was nothing to take back.

```python
document.redo() -> bool
```
Puts back the commit `undo` took back. False when there was nothing to put back.

```python
document.can_undo: bool  (property)
```
Whether `undo` has a commit to take back.

```python
document.can_redo: bool  (property)
```
Whether `redo` has a commit to put back.

```python
document.branch: str | None  (property)
```
The current branch's name, or none when the head is detached (switched to a commit id).

```python
document.branches: dict[str, str]  (property)
```
Every branch, name to the id of its tip commit.

```python
document.branch_new(name: str, at: 'str | None' = None) -> None
```
A new branch. Without a commit id it starts at the head and the document switches onto it; with one it starts there.

```python
document.switch(name_or_commit_id: str) -> None
```
Moves the head to the branch of that name, else to the commit of that id, which detaches the head. The nodes follow.

```python
document.branch_rename(old: str, new: str) -> None
```
Renames a branch; refused when the old name is missing or the new one is taken.

```python
document.branch_delete(name: str) -> None
```
Deletes a branch; the current branch is refused. Its commits stay, as tips.

```python
document.tips() -> list[Commit]
```
The tips of the lines no branch names — what an undo followed by an edit leaves behind — each as a whole `Commit`.

```python
document.log(branch: 'str | None' = None) -> list[Commit]
```
The commits of a branch's line, newest first, the root `c0` last; with no branch, the line from the head back to the root.

```python
document.head: Commit  (property)
```
The commit the document is at.

```python
document.evaluate(cheap_only: bool = False, *, cancel=None) -> list[dict[str, Any]]
```
Evaluates the nodes that are stale (only the cheap kinds when asked) and answers the status of every node: `ok`, `error`, `blocked` or `pending`.

```python
document.evaluate_with(progress: 'Callable[[str, str, int, int], None] | None', cheap_only: bool = False, *, cancel=None) -> list[dict[str, Any]]
```
`evaluate`, with every kernel call's progress heard by a callback as `(node, phase, done, total)`: `node` the id of the node being built, `phase` a short name, `done` of `total` steps within it. Every heavy node reports `start` before it runs, so a progress bar knows what is building and a host that crashes knows which node to leave out next time. The statuses are the same as `evaluate`'s; a cheap-only pass reports nothing. The callback runs on the calling thread, often, and must not touch the document.

`evaluate_with(progress, cheap_only=False)`; `progress` None is silent.

```python
document.errors() -> list[dict[str, Any]]
```
The nodes the evaluation left in error or blocked, each with its message.

```python
document.diagnostics() -> Diagnostics
```
The last evaluation as `Diagnostics`, in document order, each naming its node in `nodes`: a failed node an error `node_error` (the refusal; `faces` and `edges` those it names), a node blocked by a failed one an error `node_blocked` (`nodes` it, then the blocking one), a suppressed node info `node_suppressed`, one past the rollback marker info `node_rolled_back`; an evaluation a cancel stopped ends with an error `cancelled` naming the node. Does not evaluate: a document never evaluated has none.

```python
document.value(id: str) -> Any
```
A node's value: a number, a point or list, a record, or text. raises `BuildError` for a node with none (missing, or in error).

```python
document.eval(text: str, params: 'Mapping[str, Any] | str | None' = None) -> Any
```
A text evaluated against the document as it is: an expression, its `=` optional (`w / 2`, `=c.max.z`, `2.5`, `=3 cm`), answered as `value` answers a node's. `evaluate` builds the nodes, `eval` reads a text. Parameters are evaluated from their literals on every call, with the overrides laid over them for this call only: name to a literal, an `"=expression"`, or none to take one away. A node is read as the last evaluate left it, and only while it is current. A body offers `min`, `max` and `centroid`, each a point. Changes nothing, so it is allowed while a batch, a preview or a probe is open. raises `BuildError` for a text that does not evaluate, an unknown name, a cycle, a node changed or not evaluated since the last evaluate, or a node that reads a parameter the overrides change.

`eval(text, params=None)` evaluates first, as `value` does; `params` is a mapping or its JSON text, and the answer is parsed.

```python
document.result(id: str) -> Any
```
What a node evaluated to, by its kind: a `Solid` (solids and sheets), a `Profile`, a list of profiles, a `NurbsCurve`, a `Subd`, a list of these for a node run over a list (each item also read as `id#i`), or the `value` of a number, point, record, list and the like; none for no such node or one that failed. Each handle is the caller's own and outlives later edits.

```python
document.result_garment(id: str) -> Garment
```
Node `id`'s value as a `Garment`: a `garment.garment` node, or any node that evaluates to one. Its lengths are in the document's units (convert a non-millimetre garment to millimetres before `Garment.to_aama()`). A missing node, one that failed or one of another kind raises `BuildError`.

```python
document.materials() -> dict[str, dict[str, Any]]
```
The document's own physical materials by name, as `{"op": "material", "name": ..., "material": {...}}` sets them (`"material": null` removes one): each a `density` in kg/m^3 and the optional moduli, saved in the file and undone with the rest. A `part.properties` node whose `material` names one gets its density, before the built-in table and the process's user materials.

```python
document.revision: int  (property)
```
A counter that moves once with every change to the document's state — an apply, an undo or redo, a branch made, switched to or deleted, a preview frame, a batch's end — and never with an evaluation, a save or a read. A new or loaded document starts at 1. A page keys what it read on it and asks again only when it moved.

```python
document.rollback: int | None  (property)
```
The rollback marker's position: the nodes before it are evaluated, those from it on are rolled back — not evaluated, status `rolled_back`, their `suppressed` flags untouched — and a live node reading one fails, naming it. `None` for no marker. The `{"op": "rollback", "at": n}` op moves it (`at` null takes it away, `"after": id` puts it just after a node) as one undoable commit, it is saved in the file, and a node added without a position lands at the marker.

```python
document.roll_to(at: 'int | None' = None, after: 'str | None' = None, message: 'str | None' = None) -> Any
```
Moves the rollback marker: to position `at`, just after node `after`, or with neither takes it away — the `rollback` op, applied as one undoable commit. Both given, an `after` that names no node, or a position past the end raises `BuildError`.

```python
document.add_folder(name: str, entries: 'Iterable[str]' = (), parent: 'str | None' = None, message: 'str | None' = None) -> dict[str, Any]
```
A feature-tree folder, made if new, holding the nodes listed besides those it holds — each leaving the folder it was in, since a node sits in one folder at most — and, when given, sitting inside another folder. Folders are organisation only: what the document builds does not change. The `{"op": "folder", "name": ..., "folder": {"parent", "collapsed", "suppressed", "entries"}}` op, changing only the keys it gives, as one undoable commit; saved in the file. An unknown node or parent, or a folder put inside itself, raises `BuildError`, naming it.

`add_folder(name, entries=(), parent=None)`.

```python
document.suppress_folder(name: str, suppressed: bool = True, message: 'str | None' = None) -> dict[str, Any]
```
Suppresses a folder, or brings it back: evaluation leaves out every node in it and in the folders inside it, as if each were suppressed — their readers read their main input — while the nodes' own `suppressed` flags stay as they were. One undoable commit.

```python
document.collapse_folder(name: str, collapsed: bool = True, message: 'str | None' = None) -> dict[str, Any]
```
Marks a folder shown closed, or open: a flag for the application, saved with the document and never read by evaluation. One undoable commit.

```python
document.remove_folder(name: str, message: 'str | None' = None) -> dict[str, Any]
```
Removes a folder; its nodes and the folders inside it go to the folder it sat in (the top of the tree when none). One undoable commit.

```python
document.move(id: str, before: 'str | None' = None, after: 'str | None' = None, at: 'int | None' = None, message: 'str | None' = None) -> dict[str, Any]
```
Moves a node just before or just after another node, or to a position: the `{"op": "move", "id", "before" | "after" | "at"}` op, one undoable commit. Document order changes no result. A move that would put the node above something it reads — a node it names, a variable reading one, a selection, a relation, a driving dimension — or below a node reading it raises `BuildError`, naming that dependency (`` move: `p2` reads `p1`, so it cannot go above it ``).

`move(id, before=None, after=None, at=None)`: give one.

```python
document.tree() -> list[dict[str, Any]]
```
The feature tree in document order: each item a node (its id, its kind, and whether evaluation leaves it out — its own flag, the active configuration's, or a suppressed folder's) or a folder (its name, whether it is collapsed and suppressed, and its items). A folder stands where its first node is; one holding none after the rest.

```python
document.clear_history() -> None
```
Starts the history again from the document as it is: one root commit holding it, so an undo has nothing to take back and a redo nothing to put back; every branch but `main` is gone. The nodes and results are untouched. An app calls it after New or Open, so its first undo never empties the document. Refused while a batch, a preview or a probe is open.

```python
document.set_author(author: 'str | None') -> None
```
Who the commits made from now on are by: each commit an apply, a batch's end or a definition set records carries it as its `author`, as the log and a save write it. None or empty: no author, as before. It changes no state, records nothing and moves no revision; it is not saved, but the commits it stamped are.

```python
document.save_state() -> str
```
The document as it stands without its history, as JSON text: what a save would write after `clear_history`, written from a copy, so this document's history and revision are untouched. A replica loaded from it holds the same nodes, parameters and `meta`, with nothing to undo: how a late joiner of a shared document starts.

```python
document.provide_blob(hash: str, text: str) -> None
```
Gives the `solid.blob` nodes naming `hash` their body: a body kept outside the document by the hash of its JSON (what `document_body` writes). The hash is 64 lowercase hex digits, checked by the caller. The store is not state: never saved or undone, and giving a blob moves no revision; until it is given the node is pending, and the next evaluation computes it. Refused for a bad hash or text that is not a body.

```python
document.missing_blobs() -> list[str]
```
The hashes `solid.blob` nodes name that the document has not been given yet, in document order, each once: what to fetch before the bodies can be evaluated.

```python
document.nodes(ids: 'Sequence[str] | None' = None) -> list[dict[str, Any]]
```
The nodes as the file holds them, all of them in document order or those a list of ids names, in that order; an open batch's or preview's edits are in it. An unknown id raises `BuildError`, naming it.

```python
document.inputs(id: str, transitive: bool = False) -> list[str]
```
The ids of the nodes a node reads, in document order: those its fields name, or with `transitive` everything those read too, however far, each once. Parameters are walked through, not listed. An unknown id raises `BuildError`.

```python
document.readers(id: str, transitive: bool = False) -> list[str]
```
The mirror of `Document.inputs()`: the ids of the nodes that read a node, directly or with `transitive` however far — what removing it would break.

```python
document.probe(op: 'str | dict[str, Any]', ids: 'Sequence[str]') -> Iterator[list[dict[str, Any]]]
```
An op tried on a scratch copy: only the nodes `ids` names and what they read are evaluated, and their statuses answered. Until the probe ends, those nodes' results are the probe's and every other node's the document's; the document's nodes, history and revision are untouched, and every call that would change it is refused. A snapping tool tries a placement this way. Refused while a batch, a preview or another probe is open, for an op the copy refuses, or for an unknown id.

A context manager: `with doc.probe(op, ids) as statuses:` ends the probe on leaving, normally or by an exception.

```python
document.result_beziers(id: str, frame: 'FrameLike | None' = None) -> tuple[float, ...]
```
A curve node, a profile, a list of profiles or a sketch as rational cubic Béziers, sixteen numbers each — `x y z w` per control point, as `Profile.beziers()` gives them: a curve on its own frame, a profile on the sketch plane, or either carried onto `frame`. An open probe's value is read for a node it evaluated. A node with none — a solid, a value — raises `BuildError`.

```python
document.meta(app: str) -> Any
```
An app's own data about the document — what the last `meta` op set for it: a camera, a grid, a selection — undone and saved with the rest, never read by evaluation. None when the app keeps none.

Parsed.

```python
document.configurations() -> list[dict[str, Any]]
```
Every configuration — a version of the design: its `name`, `params` overrides, the nodes it marks `suppressed` or `hidden`, its `material` and `label` — in document order, as the file writes each. Set them with a `configurations` op, the same list; `{"op": "configuration", "name": ...}` makes one active (null: none). A spreadsheet's rows are configurations: a name and its values each.

Parsed.

```python
document.configuration() -> dict[str, Any]
```
The document as the active configuration makes it: `{"name", "params", "suppressed", "hidden", "material", "label"}`, every parameter with the overrides laid over and the ids then suppressed or hidden. What evaluation computes; `name` null when none is active.

Parsed.

```python
document.check_links(base_dir: 'FilePath | None' = None) -> list[dict[str, Any]]
```
Every linked component against its source file, in name order: `{"name", "path", "auto_update", "status", "hash", "source_hash"?, "message"?}`, the status `up_to_date`, `changed` (the file's contents differ from the embedded copy's), `missing` or `unreadable`. Paths are relative to `base_dir`, the folder the document is saved in (none: the current folder). Reads the files and changes nothing; opening a document never reads them. A link is set, moved or broken by the `link` op, or given with the `component` op's `link`.

Parsed.

```python
document.update_links(base_dir: 'FilePath | None' = None, name: 'str | None' = None, auto_only: bool = False, message: 'str | None' = None) -> dict[str, Any]
```
Takes the new copies of linked components in from their files, all in one undoable commit (`message`, else "update links"; no commit when nothing changed): one link by `name` — raises `BuildError` when its file is missing or unreadable — or every changed one, the missing ones reported and left; `auto_only` takes only the links marked `auto_update`, what an app calls after opening. Answers `{"links": [the check entries, each with "updated"], "changed": <the changed set>}`; only the derive and instance nodes of an updated component and what reads them evaluate again.

Parsed.

```python
document.check_links_from(sources: 'dict[str, str | None] | str') -> list[dict[str, Any]]
```
`Document.check_links()` with the files' text handed in rather than read: `sources` is `{path: text or null}`, keyed by the links' paths as written (null or absent: missing). For files the caller holds — an archive, a download — and the web build's only form.

Parsed; takes a dict or its text.

```python
document.update_links_from(sources: 'dict[str, str | None] | str', name: 'str | None' = None, auto_only: bool = False, message: 'str | None' = None) -> dict[str, Any]
```
`Document.update_links()` with the files' text handed in, as `Document.check_links_from()` takes it.

Parsed; takes a dict or its text.

```python
document.update_links_deep(base_dir: 'FilePath | None' = None, name: 'str | None' = None, auto_only: bool = False, message: 'str | None' = None) -> dict[str, Any]
```
`Document.update_links()` through components holding components too, bottom up: each nested link (with `auto_update` when `auto_only`) takes its source, read relative to its host's source file, the hosts above are rehashed, then their own links — one undoable commit. A source reaching back to a file on the path being updated is refused as a cycle (raises `BuildError`). The entries of nested links carry `"at"` (the component's path from the top) and `"resolved"` (the path its source was read at); `Document.update_links()` reports them and leaves them.

Parsed; in the web build Python reads the files and hands them in.

```python
document.update_links_deep_from(sources: 'dict[str, str | None] | str', name: 'str | None' = None, auto_only: bool = False, message: 'str | None' = None) -> dict[str, Any]
```
`Document.update_links_deep()` with the files' text handed in, as `Document.check_links_from()` takes it: a nested link's source keyed by its `"resolved"` path, a top link's by its own path.

Parsed; takes a dict or its text.

```python
document.feature(id: str) -> dict[str, Any]
```
A node read as a feature: `{"id", "kind", "name"?, "health", "state", "message"?, "by"?, "warnings", "entities", "parents", "children", "bodies", "traced", "faces"?, "edges"?}`. `health` is `ok`, `warning` (it evaluated, past a deferred input that failed or giving an empty list), `error` (it failed, or is blocked by the failed node `by`), `pending`, `suppressed`, `rolled_back` or `unknown`, from the last evaluation. `entities` names the faces and edges of node `of`'s result the refusal is about — those the message names, or else the picks of its edge or face list that fail alone, such as the edges a fillet could not round. `parents` and `children` are its direct `Document.inputs()` and `Document.readers()`; `bodies` one `{"type", "faces", "edges"}` per solid or sheet it gives. Where `traced`, `faces` and `edges` say what it did to what it was given: `created` and `modified` (indices into its result), how many it `kept`, and by input the indices of those it `deleted`. The faces are read on a tracked copy of the evaluation brought up to date first, so the call computes what changed upstream of the node. An unknown id raises `BuildError`.

Parsed.

```python
document.owners(id: str) -> dict[str, list[dict[str, str]]]
```
Which node made each face and edge of a node's result, and which last changed it: `{"faces": [{"created", "modified"}], "edges": [...]}`, one row per face and edge in the result's order. A face is kept by a node that leaves it one face with its own id (a face a fillet trims stays the same face), modified where it is split, merged or renumbered, and made where it comes from no input; a face never changed after it was made has its maker as both. Made inside a jig instance or a component, or by a node run over a list, it is that node's. Read afresh from the current model each time: an upstream edit that changes how many faces a node makes moves the indices, never who made what. A node that did not evaluate, or whose result is no solid or sheet, raises `BuildError`.

Parsed.

```python
document.definition(id: str) -> dict[str, Any]
```
A node's arguments as data: `{"id", "kind", "name"?, "hidden"?, "suppressed"?, "args": [...]}`, one row per parameter of its kind in order — what `Document.kinds()` says of it (`role`, `type`, `default`, `range`, ...), whether the node `written` it, and its `value` (as written, else the default, else null). Edit and give it back to `Document.set_definition()`. An unknown id raises `BuildError`.

Parsed.

```python
document.set_definition(id: str, args: 'dict[str, Any] | list[dict[str, Any]] | str', message: 'str | None' = None) -> dict[str, Any]
```
Writes a node's arguments back, one undoable commit (`message` optional): `args` an object of argument name to value (null: back to its default), or the `args` list `Document.definition()` gave — or the whole definition — edited. Only the arguments that differ are set, and none differing commits nothing. The changed set, as `Document.apply()`'s; an argument the kind does not have raises `BuildError`.

Takes a dict, a list or their text; parsed.

```python
document.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

### Commit

```python
class Commit
```

One commit of a `Document`'s history, as plain data: what `Document.log()`, `Document.tips()` and `Document.head` return.

```python
commit.id  (attribute)
```
The commit's id; `c0` is the root.

```python
commit.parents  (attribute)
```
The ids of the commits it follows.

```python
commit.message  (attribute)
```
The message it was recorded with; none when not set.

```python
commit.author  (attribute)
```
Who recorded it; none when not set.

```python
commit.time  (attribute)
```
When it was recorded; none when not set.

```python
commit.ops  (attribute)
```
The ops it applied, each as the record that was sent.

### Table

```python
class Table
```

A custom table as the model filled it, as plain data: what `Document.table()` returns.

```python
```
A table from its title, column names and rows.

```python
table.title  (attribute)
```
Its title; empty when not set.

```python
table.columns  (attribute)
```
Its column names, in order (`qty` last where grouped).

```python
table.rows  (attribute)
```
Its rows, one cell per column: a number, text, true/false or a point.

```python
table.records() -> list[dict[str, Any]]
```
Its rows, each a mapping of column name to cell.

```python
table.column(name: str) -> list[Any]
```
The cells of one column, by name, in row order; raises `CadaclysmError` for a name it has no column of.

### SubdMesh

```python
class SubdMesh
```

One level of a cage's smooth surface, as `Subd.smooth_mesh()` returns it: `positions` and `normals` (limit positions and unit outward limit normals, three numbers a vertex), `indices` (three vertex ids a triangle) and `triangle_face` (the face of the **full** cage each triangle lies on; on a mirrored half, face `f` of the half is `f` and its reflection `f + len(faces)`). Copied out of the cage, so it outlives it; the arrays are writable. At the C ABI the same arrays are views into the cage's handle, good until that handle is freed.

```python
subdMesh.positions  (attribute)
```
The limit positions, an (n, 3) float64 array.

```python
subdMesh.normals  (attribute)
```
The unit outward limit normals, an (n, 3) float64 array matching `positions`.

```python
subdMesh.indices  (attribute)
```
The triangles, an (m, 3) uint32 array of ids into `positions`.

```python
subdMesh.triangle_face  (attribute)
```
The cage face each triangle lies on, an (m,) uint32 array: the **full** cage's numbering (see above for a mirrored half).

### SubdReport

```python
class SubdReport
```

What `Subd.to_solid()` did and how close it came, as plain data: how many patches were built exactly from their own net (`regular`) and how many from a refined neighbourhood (`refined`), the Catmull-Clark `steps` taken first, the deepest local refinement a patch needed (`levels`), and the two figures the options bound — the largest `deviation` from the limit surface and the largest tangent break `g1_angle` (radians) across a side that is not creased — with the world points they were measured at; and how the patches were packed into faces.

```python
subdReport.regular  (attribute)
```
Patches built exactly from their own net, with no refinement.

```python
subdReport.refined  (attribute)
```
Patches built from a refined neighbourhood.

```python
subdReport.steps  (attribute)
```
The Catmull-Clark steps taken before the patches were cut: 1 or 2.

```python
subdReport.levels  (attribute)
```
The deepest local refinement a patch took; 0 when none was refined.

```python
subdReport.deviation  (attribute)
```
The largest deviation from the limit surface, as a fraction of the cage's bounding-box diagonal.

```python
subdReport.g1_angle  (attribute)
```
The largest tangent break across a side that is not creased, in radians.

```python
subdReport.deviation_at  (attribute)
```
The world point `deviation` was measured at, three numbers.

```python
subdReport.g1_at  (attribute)
```
The world point `g1_angle` was measured at, three numbers.

```python
subdReport.faces  (attribute)
```
The solid's faces: one per packed rectangle of patches, or one per patch with packing off.

```python
subdReport.packed_faces  (attribute)
```
How many of those faces hold more than one patch merged into one surface; 0 with packing off.

### Subd

```python
class Subd
```

A Catmull-Clark control cage: positions, faces, creased edges, pinned vertices, an optional mirror plane, and the selection of the edit that made it. It is immutable — every edit returns a new `Subd`, whose `selection` names what that edit touched — and `Subd.to_solid()` turns it into an exact B-rep that every `Solid` call takes. Close it when done, or let the language's scope do it; see Lifetimes. A refusal raises `BuildError` with the kernel's own words.

What the conversion to a solid does and does not do: it cuts **one NURBS face per quad after one Catmull-Clark step, or two when a quad of the first step has two extraordinary corners** (every cylinder primitive; `SubdReport.steps` says which) — so a cage quad gives 4 faces after one step, an n-gon n, and the 6-sided plain cylinder gives 144 — with a tangent-continuous block at each extraordinary vertex. A smooth vertex of high valence (7 or more on these primitives) may be refused at the default tolerances, with the measured figures: a plain 7-sided cylinder is, while an 8-sided one with creased rims converts. A crease or boundary side with 4 or more faces on one side has no tangent plane there, so a conversion through one may be refused. Fillets along edges that are splines are not available yet. At the C ABI, the arrays `Subd.positions` and `Subd.smooth_mesh()` give are views into the cage's handle, good until that handle is freed.

```python
subd.close() -> None
```
Free this handle now. The garbage collector, or the language's scope, does it otherwise.

```python
Subd.cuboid(size: Sequence[float] = (2.0, 2.0, 2.0), segments: Sequence[int] = (1, 1, 1)) -> Subd
```
A box of `size` (x, y, z), centred on the origin, with `segments` quads along each axis (1 to 1024 each). Default: a 2 x 2 x 2 box of one quad a side.

```python
Subd.cylinder(radius: float = 1.0, height: float = 2.0, sides: int = 8, rings: int = 1, creased_rims: bool = True) -> Subd
```
A cylinder along +Z: one n-gon cap per end with `sides` sides and `rings` bands of quads between them. With `creased_rims` (the default in Python) the two rim loops are creased, so the caps stay flat; an uncreased cylinder of 9 or more sides is refused by `Subd.to_solid()` at the default tolerances.

```python
Subd.sphere(radius: float = 1.0, segments: int = 2) -> Subd
```
A quad ball of `radius`: a cube grid with `segments` quads per edge (at most 1024), each vertex pushed out to the radius.

```python
Subd.torus(major: float = 3.0, minor: float = 1.0, around: int = 12, tube: int = 8) -> Subd
```
A torus around +Z, all quads: `around` steps about the axis at radius `major`, `tube` steps round the tube of radius `minor`.

```python
Subd.from_parts(positions: 'Sequence[Sequence[float]] | numpy.ndarray', faces: 'Sequence[Sequence[int]]', creases: 'Iterable[tuple[int, int]]' = (), pins: Iterable[int] = (), symmetry: 'tuple[str, float] | None' = None) -> Subd
```
A cage from its parts, the lossless inverse of reading them back: `positions` (n, 3), `faces` lists of vertex ids, `creases` (a, b) pairs that are edges, `pins` vertex ids, and `symmetry` `None` or an axis (`"x"`, `"y"` or `"z"`) with a tolerance, for a mirrored half, as `Subd.symmetry` reports it. The new cage selects nothing. A malformed cage raises `BuildError`.

```python
subd.positions: numpy.ndarray  (property)
```
The cage's vertices, an (n, 3) float64 array of your own: a copy.

```python
subd.faces: list[list[int]]  (property)
```
Each face's vertex ids, in loop order.

```python
subd.creases: list[tuple[int, int]]  (property)
```
The creased edges, each as (smaller id, larger id), sorted.

```python
subd.pins: list[int]  (property)
```
The pinned vertices: they refine as corners and stay put.

```python
subd.symmetry: tuple[str, float] | None  (property)
```
`None` for an ordinary cage; for a mirrored half, the plane's axis (`"x"`, `"y"` or `"z"`) and how far from it a vertex counts as on it.

```python
subd.selection: tuple[str, list] | None  (property)
```
What the edit that made this cage touched: `"vertices"` or `"faces"` with ids, or `"edges"` with (a, b) pairs; `None` for a cage no edit selected (a primitive, `Subd.from_parts()`, the mirror calls).

```python
subd.transform(selection: 'tuple[str, Sequence]', matrix: 'Sequence[float] | Sequence[Sequence[float]]') -> Subd
```
A new cage with the selected elements moved by `matrix`, and the same elements selected. `selection` is `"vertices"`, `"edges"` or `"faces"` with ids (edges as (a, b) pairs); `matrix` is sixteen numbers column-major. A rotation about a point is baked into the matrix by the caller.

```python
subd.crease(edges: 'Iterable[tuple[int, int]]', on: bool = True) -> Subd
```
A new cage with `edges` ((a, b) pairs) creased, or un-creased when `on` is `False`; it selects them. A pair that is not an edge raises `BuildError`.

```python
subd.pin(vertices: Iterable[int], on: bool = True) -> Subd
```
A new cage with `vertices` pinned (they refine as corners and stay put), or released when `on` is `False`; it selects them.

```python
subd.extrude(faces: Iterable[int], distance: float) -> Subd
```
A new cage with `faces` pushed out by `distance` along each connected region's average normal, with a quad wall on each boundary edge. The moved faces keep their ids and the new cage selects them.

```python
subd.inset(faces: Iterable[int], amount: float, individual: bool = False) -> Subd
```
A new cage with `faces` shrunk by `amount`, in (0, 1), within their surface, and a ring of quads round each region (round each face, with `individual`). The new cage selects the inner faces.

```python
subd.subdivide(faces: Optional[Iterable[int]] = None) -> Subd
```
A new cage with `faces` subdivided once by the Catmull-Clark rules (the whole cage when no faces are given): each face becomes quads round a new point, and an unpicked face beside them takes the new edge points as corners. The whole cage keeps its smooth surface exactly. The new cage selects the new faces.

```python
subd.insert_loop(edge: 'tuple[int, int]', at: float = 0.5) -> Subd
```
A new cage with a loop of edges cut across the ring of quads through `edge` (an (a, b) pair), at `a + at * (b - a)` with `at` in (0, 1). It selects the new loop.

```python
subd.edge_loop(edge: 'tuple[int, int]') -> list[tuple[int, int]]
```
The loop of edges through `edge`, straight across each valence-four vertex, the picked edge first and each pair smaller id first; empty when `edge` is not an edge of the cage.

```python
subd.mirror_on(axis: str) -> Subd
```
The positive half of the cage across the plane perpendicular to `axis` (`"x"`, `"y"` or `"z"`), as a mirrored cage: every later edit keeps it symmetric.

```python
subd.mirror_off() -> Subd
```
The mirror baked: the whole cage as an ordinary one, no longer mirrored.

```python
subd.full() -> Subd
```
The whole cage of a mirrored half — the half's vertices first, then the reflections of those off the plane — or a copy of an ordinary cage.

```python
subd.smooth_mesh(levels: int = 3) -> SubdMesh
```
The smooth surface refined `levels` times (1 to 6, 3 by default), as a `SubdMesh`.

```python
subd.pick(point: Point3, kind: str) -> int | tuple[int, int] | None
```
The cage element of `kind` (`"vertex"`, `"edge"` or `"face"`) under `point`, a point on or near the smooth surface: a vertex or face id, or an edge as (a, b) with the smaller id first. `None` when nothing is within 0.05 of the cage's diagonal — not an error. A `point` that is not finite raises `BuildError`, which is not the same answer as nothing near.

```python
subd.to_solid(tolerance: float = 0.0001, g1_angle: float = math.radians(0.1), max_levels: int = 7, pack: bool = True) -> tuple[Solid, SubdReport]
```
The cage as an exact `Solid` and a `SubdReport` of what the conversion did. `tolerance` is the largest deviation from the limit surface as a fraction of the cage's diagonal (1e-4 by default), `g1_angle` the largest tangent break across an uncreased side in radians (0.1 degree, 0.0017453292519943296), `max_levels` the deepest local refinement (2 to 7, 7). A `tolerance` or `g1_angle` of 0 or less, or a `max_levels` of 0, takes the default; any other `max_levels` outside 2 to 7 raises `BuildError`. A cage that cannot be held within them raises `BuildError`, with the figures it measured. With `pack` (on by default) a regular, uncreased stretch of patches becomes one NURBS face, as Rhino's packed faces do, so a box cage is six faces; off, each patch (four per cage quad) is a face of its own. The patches and the figures are the same either way.

### Tool

```python
class Tool
```

A cutter: Grbl tool `number` (1 to 255, the `T` word), `diameter` and `flute_length` in mm, `feed` and `plunge` in mm/min, `rpm` its spindle speed, ramping into its cuts at `ramp_angle` radians (3 degrees, 0.05235987755982988, by default). Immutable; a job keeps its own copy.

```python
Tool.flat(number: int, diameter: float, flute_length: float, feed: float, plunge: float, rpm: float, ramp_angle: float = _RAMP_ANGLE) -> Tool
```
A flat end mill. A `number` outside 1..255, a size, feed or speed not positive and finite, or a `ramp_angle` outside (0, pi/2] radians, raises `BuildError`.

```python
Tool.ball(number: int, diameter: float, flute_length: float, feed: float, plunge: float, rpm: float, ramp_angle: float = _RAMP_ANGLE) -> Tool
```
A ball end mill, as `flat` but its tip a half sphere of the diameter; in 2.5D it cuts where a flat does, `bottom` being the tip.

```python
Tool.drill(number: int, diameter: float, flute_length: float, feed: float, rpm: float) -> Tool
```
A drill, plunging at `feed`. A job takes it for `Job.drill()` only.

```python
Tool.vbit(number: int, diameter: float, angle: float, flute_length: float, feed: float, plunge: float, rpm: float, ramp_angle: float = _RAMP_ANGLE) -> Tool
```
A V-bit (a chamfer mill), its tip a cone of full included `angle` radians, in (0, pi) — pi/2 for a 90-degree V. A job takes it for `Job.chamfer()` only. An angle outside (0, pi), or what `flat` refuses, raises `BuildError`.

```python
tool.number: int  (property)
```
The Grbl tool number, 1 to 255 (the `T` word).

```python
tool.shape: str  (property)
```
The cutting end: `"flat"`, `"ball"`, `"drill"`, `"vbit"` or `"bullnose"` — spelled as a machining view's tool description spells it.

```python
tool.diameter: float  (property)
```
The cutting diameter, in mm.

```python
tool.flute_length: float  (property)
```
How far up the cutting edge reaches from the tip, in mm.

```python
tool.angle: float | None  (property)
```
A V-bit's included angle, in radians; `None` for every other shape.

```python
tool.corner_radius: float | None  (property)
```
A bull-nose's corner radius, in mm; `None` for every other shape.

### Stock

```python
class Stock
```

The block of material a job cuts, an axis-aligned box. Immutable; a job keeps its own copy.

```python
Stock.box(min: Point3, max: Point3) -> Stock
```
The box from `min` (x, y, z) to `max`. Unless every min is below its max and all six are finite, raises `BuildError`.

```python
Stock.around(solid: 'Solid', margin: float = 0.0) -> Stock
```
`solid`'s bounds grown by `margin` in -X, +X, -Y, +Y and +Z; the bottom stays at the solid's lowest Z. A `margin` negative or not finite raises `BuildError`.

### Program

```python
class Program
```

One file a job wrote: a Grbl program (`tool` its `T` number, `name` `<job name>-T<n>`, or `<job name>-<k>-T<n>` for a repeated tool) or, from `Job.write_camotics()`, a simulation copy or the CAMotics project (`tool` 0). Read-only.

```python
program.tool  (attribute)
```
The program's Grbl `T` number, or 0 for a CAMotics project file.

```python
program.name  (attribute)
```
The program's name without extension (`<name>-T<n>`, or `<name>-<k>-T<n>` for a repeated tool) from `Job.gcode()`; the file name from `Job.write_camotics()`.

```python
program.text  (attribute)
```
The program's text.

### Job

```python
class Job
Job(stock: Stock, safe_z: float, clearance: float=1.0, tolerance: float=0.01, name: str='job', spindle_dwell: float=2.0, resolution: float=0.1)  # the constructor
```

A machining job on a `Stock`: operations kept in the order they are added, written as one Grbl 1.1 program per run of operations sharing a tool. Mutable — each operation is added in place, and a refused one leaves the job as it was. `safe_z` is the absolute Z of rapids between operations and at a program's start and end, above the stock's top; an operation enters and leaves its passes `clearance` above its top; `tolerance` fits free-form sides and offsets; `name` names the programs (`<name>-T<n>`); every program waits `spindle_dwell` seconds after starting the spindle; `resolution` is the CAMotics project's voxel size in mm. A `safe_z` not above the stock, or a setting the job refuses, raises `BuildError`.

```python
job.face(tool: Tool, z: float, stepover: float, stepdown: float) -> None
```
Face the stock's top down to `z`, in zigzag rows along X `stepover` apart and passes at most `stepdown` deep. A drill, a `z` above the stock's top, a stepover past the tool's diameter, or what the job otherwise refuses, raises `BuildError`.

```python
job.contour(tool: Tool, profile: Profile, top: float, bottom: float, side: Literal['outside', 'inside', 'on'] = 'outside', stepdown: float = 1.0, climb: bool = True, open: bool = False) -> None
```
Cut along `profile` from `top` to `bottom` in passes at most `stepdown` deep: `side` "outside" the profile, "inside" it, or "on" its line; `climb` for climb milling, else conventional; `open` to cut the outline as an open chain (only "on" its line, and with no holes). Any other `side` raises `ValueError`; what the job otherwise refuses, raises `BuildError`.

```python
job.chamfer(tool: Tool, profile: Profile, top: float, width: float, tip_offset: float = 0.0, side: Literal['outside', 'inside'] = 'outside', stepdown: float = 1.0, climb: bool = True, open: bool = False) -> None
```
Bevel `profile`'s top edge at `top` with a V-bit: a 2D chamfer `width` wide across the top face, the tip `tip_offset` below the bevel so the V's point never forms it. With the V's half angle `a`, the tip runs at `top - width / tan(a) - tip_offset` (in passes at most `stepdown` deep) and the tool's centre `tip_offset * tan(a)` beside the profile. `side` "outside" bevels a part inside the profile, "inside" the rim of a hole or pocket it bounds; `climb` as for `Job.contour()`; `open` reads the outline as an open chain with the part on its left. Any other `side` raises `ValueError`; a tool that is not a V-bit, a width not positive or more than the cone cuts at that tip offset, a negative tip offset, or what the job otherwise refuses, raises `BuildError`.

```python
job.pocket(tool: Tool, profile: Profile, top: float, bottom: float, stepover: float, stepdown: float) -> None
```
Clear `profile` — its holes left standing as islands — from `top` to `bottom`, in rings `stepover` apart (at most the tool's radius) and passes at most `stepdown` deep. What the job refuses raises `BuildError`; a pocket too small for the tool is refused by `Job.gcode()`, naming the operation.

```python
job.drill(tool: Tool, points: Iterable[Point2], top: float, bottom: float, peck: float | None = None) -> None
```
Drill a hole at each (x, y) of `points` from `top` to `bottom`, pecking `peck` deep at a time (retracting between pecks), or straight to depth for none. A point that is not two numbers raises `ValueError`; a tool that is not a drill, no points, or what the job otherwise refuses, raises `BuildError`.

```python
job.gcode() -> list[Program]
```
The job as Grbl 1.1 programs, one per run of consecutive operations sharing a tool (T1, T2, T1 gives three), each named `<name>-T<n>` (or `<name>-<k>-T<n>` for run `k` of a tool that runs more than once); an empty list for a job with no operations. An operation whose geometry the tool cannot cut (named by its index and kind) raises `BuildError`.

```python
job.write_camotics(path: FilePath) -> list[str]
```
A CAMotics project at `path` and its files beside it, named after the project's file stem (`out/part.camotics` writes `out/part-T1.nc`), not the job's name: each program, a simulation copy of it (`.sim.nc`, which the project lists), and the project last. Creates the directory. Returns the paths written, the project last. A path with no file stem, what `Job.gcode()` refuses, or a file that cannot be written, raises `BuildError`.

```python
job.machine(part: 'Solid', end_mill: 'Tool | Iterable[Tool]', drills: Tool | Iterable[Tool] = (), stepover: float | None = None, stepdown: float | None = None, skin: float = 0.3, peck: float | None = None, corner_relief: bool = False) -> Report
```
Recognise `part` — a solid inside the job's stock — by Z-level sectioning, and append the operations that make it: one face (if the stock top is above the part's top), the pockets level by level from the top down, then one drill per drill tool and bottom. `end_mill` must be a flat or ball tool, not a drill; `drills` are tried against each hole found, the closest match within 0.05 mm winning. `end_mill` may also be a list of end mills, largest first: the first clears as above, and each later one cleans only what the earlier ones left — inside corners, regions too narrow for them, and holes no drill matches — with pockets of its own after the earlier tools' and before the drills. Each later tool's stepover and stepdown default to its own; one given applies to the first and is clamped to each later tool's radius and flutes. The report then lists only what no end mill reached; a corner, or a region too narrow, names the smallest end mill that tried. `stepover` defaults to `0.4 x diameter`, `stepdown` to `min(diameter / 2, flute_length)` (`None` asks for the kernel's own default for either); `skin` (at least 0, default 0.3) is how far above the part's lowest point the outline stops, so the part stays attached to the stock — `0` cuts through; `corner_relief` (default off) relieves every inside corner the smallest end mill leaves with a dog-bone: the cutter runs on along the corner's bisector until its edge touches the corner, notching both walls by `r (1 - sin(θ/2))` for a corner of angle `θ` — 0.293 mm for a 2 mm end mill at a right angle. Each comes back as a `relief` item in place of its corner item: the vertex, the notch depth as `size`, the tool and Z range in `reason`, the notch as its region. Narrow regions, undercuts, holes and slopes are never relieved. `peck` is passed to every drill operation (`None` for none). Returns a `Report` of what could not be cut — nothing that would gouge is ever emitted; a feature the tools can't make is machined as far as possible and reported instead. The job changes only on success: what the kernel otherwise refuses (a drill as `end_mill`, a `drills` entry that isn't a drill, a tool number clashing with one already in the job, `part` outside the stock, a `skin` negative or not less than the part's height, no level found, a stepover or stepdown out of range, an empty list of end mills, one not smaller than the one before it, two sharing a number) raises `BuildError` and leaves the job exactly as it was.

```python
job.machining_time(rapid_rate: float, max_feed: 'float | None' = None, max_rpm: 'float | None' = None, tool_change: float = 0.0, acceleration: 'float | None' = None) -> MachiningTime
```
How long the job takes, per operation and in all, as a `MachiningTime`, on a machine rapiding at `rapid_rate` mm/min whose tool changes take `tool_change` seconds (charged to every program after the first), with feeds capped at `max_feed` mm/min, the spindle at `max_rpm` and the axes accelerating at `acceleration` mm/s^2 — each `None` for none. Feed moves run at their feed, rapids at the rapid rate, arcs are timed along the arc, and every program waits the job's `spindle_dwell`; with an acceleration every move ramps from and to its junctions, passing at full speed only where moves meet tangentially at one rate. A rate or limit not positive, a negative tool change time, or what `Job.gcode()` refuses, raises `BuildError`.

```python
job.operations() -> list[Operation]
```
Every operation added to this job so far, in order — whether by `Job.face()`, `Job.contour()`, `Job.pocket()`, `Job.drill()` or `Job.machine()` — as a list of `Operation`.

```python
job.show(part: Optional[Solid] = None, tolerance: float = 0.05) -> None
```
Play the job on its stock with the GPU view library, in the one shared window, from its start at real time, and return at once. The window's keys drive it — space plays or pauses, left and right step a move, up and down multiply the speed by 4 or divide it, Home and End seek the start and the end, L loops — and its title is the status line (`move 370 of 638 · T1 flat 6 mm · X12.3 Y-4.0 Z7.0`). `part`, a `Solid`, colours the stock by deviation from it. The terminal library cannot cut a stock and refuses. In the notebook, draw with `show(job, part)`.

```python
job.view(part: Optional[Solid] = None, tolerance: float = 0.05) -> dict[str, Any]
```
`Job.show()` in a fresh window that blocks until it is closed; returns the camera and the last pick, as `Solid.view()` does.

```python
job.stock: tuple[tuple[float, float, float], tuple[float, float, float]]  (property)
```
The stock's box as the job holds it, `((min_x, min_y, min_z), (max_x, max_y, max_z))` — what `Stock.box()` was given, or what `Stock.around()` worked out.

```python
job.tools: dict[int, Tool]  (property)
```
The tools this job was given — by `Job.face()`, `Job.contour()`, `Job.pocket()`, `Job.drill()` and `Job.machine()` (the end mill and drills its operations use; it refuses two different tools offered under one number) — by Grbl number, so a `Program`'s `tool` finds its tool. A refused call adds none. A new mapping each time.

### CuttingTable

```python
class CuttingTable
```

Feeds and speeds: cutting data keyed by stock material and tool material (`"hss"` or `"carbide"`) — a surface speed `Vc` in m/min and a chip load per tooth `fz` in mm for each pair. A tool of diameter `D` with `z` flutes spins at `rpm = Vc * 1000 / (pi * D)` and feeds at `rpm * fz * z`: the speed is capped at `max_rpm` first, and the feed, from the capped speed, at `max_feed` (`None` for no limit). Mutable.

```python
```
A table: with `starter`, the built-in starting values for `"aluminium"`, `"mild_steel"`, `"stainless"`, `"brass"`, `"plastic"` and `"wood"`, each for both tool materials — starting values for a tool of about 6 mm, to tune on the machine, not handbook data; without, empty.

```python
cuttingTable.set(material: str, tool_material: str, surface_speed: float, chip_load: float) -> None
```
Set the row for `material` and `tool_material`: `surface_speed` in m/min, `chip_load` per tooth in mm, replacing any row for the pair (a starter one included). An empty material, an unknown tool material, or a speed or chip load not positive and finite raises `BuildError`, the table unchanged.

```python
cuttingTable.rpm(material: str, tool_material: str, diameter: float, max_rpm: 'float | None' = None) -> float
```
The spindle speed, in rev/min, for a tool of `diameter` mm, capped at `max_rpm`. No row for the pair, an unknown tool material, or a diameter not positive raises `BuildError`.

```python
cuttingTable.feed(material: str, tool_material: str, diameter: float, flutes: int, max_rpm: 'float | None' = None, max_feed: 'float | None' = None) -> float
```
The feed, in mm/min, for a tool of `diameter` mm with `flutes` teeth: the capped speed times the chip load times `flutes`, capped at `max_feed`. What `CuttingTable.rpm()` refuses, or no flutes, raises `BuildError`.

```python
cuttingTable.tool(tool: Tool, material: str, tool_material: str, flutes: int, max_rpm: 'float | None' = None, max_feed: 'float | None' = None) -> Tool
```
A new `Tool`: `tool` with its spindle speed and feed from the table for its own diameter, and its plunge half the feed (a drill's is its feed). What `CuttingTable.feed()` refuses raises `BuildError`.

### MachiningTime

```python
class MachiningTime
```

A job's estimated machining time, read by `Job.machining_time()`. Read-only.

```python
machiningTime.operations  (attribute)
```
Each operation's figures, in job order, as `OperationTime`s.

```python
machiningTime.total  (attribute)
```
The whole job, in seconds: every operation's `seconds`, summed.

```python
machiningTime.tool_changes  (attribute)
```
How many tool changes the estimate counts: one fewer than the job's programs.

```python
machiningTime.sheet  (attribute)
```
A setup sheet: one line per operation (kind, tool, diameter, rpm, feed, cut and rapid lengths, time), then the total.

### OperationTime

```python
class OperationTime
```

One operation's figures in a `MachiningTime`, for a setup sheet. Read-only.

```python
operationTime.kind  (attribute)
```
`"face"`, `"contour"`, `"pocket"`, `"drill"` or `"chamfer"`.

```python
operationTime.tool  (attribute)
```
Its Grbl `T` number.

```python
operationTime.figures  (attribute)
```
Its figures by name, in a fixed order: `diameter` (mm), `rpm`, `feed` and `plunge` (mm/min, capped at the machine's), `cutting_length` and `rapid_length` (mm), `cutting_seconds`, `rapid_seconds`, `change_seconds` (tool change and spindle dwell) and `seconds` (all of them). In Python each also reads as an attribute (`op.rpm`).

### Report

```python
class Report
```

What `Job.machine()` could not make: a read-only sequence of `ReportItem`, in the order found, read once when `machine` returns. `len(report)` counts the items, it iterates and indexes them, and `str(report)` is the kernel's own text — one line per item, or "nothing left uncut"; `bool(report)` is `True` when it has items.

### ReportItem

```python
class ReportItem
```

One thing `Job.machine()` left uncut, one of `Report`'s items. Read-only.

```python
reportItem.kind  (attribute)
```
`"corner"` (material the end mill doesn't reach), `"hole"` (a round hole no drill matches or a matched drill can't make), `"slope"` (a face that is neither horizontal nor vertical, cut as steps), `"undercut"` (material under an overhang), `"too_deep"` (a level below the end mill's flute length, cut only that far) or `"relief"` (an inside corner cut beyond the part on purpose — a dog-bone, `corner_relief`).

```python
reportItem.at  (attribute)
```
The item's XYZ location — a centroid for an area, the axis point at the top for a hole.

```python
reportItem.size  (attribute)
```
An area in mm^2 for `corner`/`undercut`, a diameter in mm for `hole`, a height in mm (its Z range) for `slope` and `too_deep`, and the notch depth in mm for `relief`.

```python
reportItem.reason  (attribute)
```
One sentence naming the cause and the tool involved.

```python
reportItem.top  (attribute)
```
The highest Z the item stands at: a corner's or undercut's band top, a hole's top, a slope's top, or for `too_deep` the flutes' reach.

```python
reportItem.bottom  (attribute)
```
The lowest Z the item stands down to: the floor a corner or undercut reaches, a hole's floor, a slope's foot, or for `too_deep` the level.

```python
reportItem.region  (attribute)
```
The XY area the item covers, as a list of `Profile`: a corner's or undercut's piece, a hole's disc, the area a slope's face covers, or for `too_deep` the reachable area cut short (the whole stock when it is the part's top).

### Operation

```python
class Operation
```

One operation of a `Job`, read back by `Job.operations()`. Read-only.

```python
operation.kind  (attribute)
```
`"face"`, `"contour"`, `"pocket"`, `"drill"` or `"chamfer"`.

```python
operation.tool  (attribute)
```
Its Grbl `T` number.

```python
operation.params  (attribute)
```
A dict of the operation's own arguments, in the kind-specific order it stores them — z, top, bottom, stepover, stepdown, side, climb, open, peck and the point count, with a profile summarised by its bounds. `side` reads as `"outside"`/`"inside"`/`"on"`; `climb` and `open` as a bool; `points` as an int; a `NaN` `peck` as `None`; every other value stays a float.

### Sketch

```python
class Sketch
```

A 2D sketch of points, lines, circles, arcs and free curves (Bezier, conic, NURBS), held by geometric constraints and dimensions and solved on request — the sketcher a parametric part starts from. Draw roughly, constrain, `Sketch.solve()`, then hand `Sketch.profiles()` to `Solid.extrude()` or any other verb that takes a `Profile`.

The primitives take ids: `Sketch.add_point()` makes a point, and `Sketch.add_line()`, `Sketch.add_circle()`, `Sketch.add_arc()`, `Sketch.add_ellipse()`, `Sketch.add_elliptical_arc()`, `Sketch.add_fitted_spline()` and `Sketch.add_text()` run through points already there. The calls ending in `_at` take coordinates instead and make their own points: `Sketch.add_circle_at()`, `Sketch.add_arc_at()`, `Sketch.add_rect_at()`, `Sketch.add_polygon_at()`, `Sketch.add_ellipse_at()`, `Sketch.add_fitted_spline_at()`, `Sketch.add_text_at()`, `Sketch.add_equation_curve_at()` and the slots (`Sketch.add_slot_at()`, ...) return every id they made. Editing calls cut and join what is there: `Sketch.split()`, `Sketch.break_curve()`, `Sketch.trim()`, `Sketch.extend()` and `Sketch.offset()`.

Entities and constraints are named by integer ids, which are never reused. Entity kinds are `"point"`, `"line"`, `"circle"`, `"arc"`, `"free_curve"`, `"ellipse"`, `"elliptical_arc"`, `"fitted_spline"`, `"text"` and `"equation_curve"`; a constraint's kind is the name of the method that added it (`"point_line_distance"`, ...), but for `Sketch.radius_of()`, whose kind is `"radius"`. Lengths are the kernel's own unitless numbers, angles radians. A sense is `"auto"` (taken from the geometry when the constraint is added), `"positive"` (a line and a circle: the centre on the left of the line, from its first point to its second; two circles: touching from outside) or `"negative"` (the centre on the right; one circle inside the other); an end is `"start"` or `"end"`.

A constraint that conflicts with the ones already there is refused when it is added, the refusal naming the constraints it fights, so a sketch is never left over-constrained by an edit; a redundant one (already implied) is kept and reported by `Sketch.diagnose()`. An edit that will not converge (`Sketch.set_value()`, `Sketch.set_driving()`) rolls the sketch back to where it was. Close it when done, or let the language's scope do it; see Lifetimes.

A dimension can be named (`Sketch.set_dimension_name()`, or a dimension verb's `name`) and can hold an `"=expression"` instead of a number: `=text` in the document's units, an angle in radians (`deg(30)` or `30 deg` for thirty degrees), reading the sketch's own parameters (`Sketch.set_param()`) and other named dimensions, evaluated again before every solve. A cycle, an unknown name, an expression on a driven dimension and a value of the wrong dimension (an angle where a length goes) are refused, and the sketch is left as it was. `Sketch.save()` keeps it all as JSON text and `Sketch.load()` reads it back.

A pattern's counts and a polygon's sides take the same `"=expression"`s (`Sketch.pattern_circular()`, `Sketch.pattern_rectangular()`, `Sketch.add_polygon_at()`, `Sketch.set_count()`), evaluated before every solve. Each pattern and polygon is kept as a feature (`Sketch.features()`); when a count changes its copies are rebuilt: those past the new count go with their constraints (the ones added to them by hand too), new ones are held as the verb holds them, and their ids are new — read them with `Sketch.feature()`. A count that is not a whole number, below the minimum or above the maximum, or reads an unknown name, is refused naming the feature (`circular pattern 0: ...`), the sketch as it was.

In Python an unknown sense or end name raises `ValueError`; every other wrapper raises its kernel error.

```python
Sketch.from_profile(profile: Profile, infer: bool = True, tolerance: 'float | None' = 1e-06) -> Sketch
```
A sketch of `profile`'s lines, arcs and curves, joined end to end by coincident constraints, holes included. With `infer` (the default) it also adds every constraint the geometry already meets within `tolerance` — horizontal and vertical lines, tangent joints, concentric arcs, equal radii — so the profile comes back as a sketch a designer can dimension. Ends within `tolerance` (1e-6 by default) count as joined.

```python
sketch.close() -> None
```
Free this handle now. The garbage collector, or the language's scope, does it otherwise.

```python
sketch.add_point(x: float, y: float) -> int
```
A free point at (`x`, `y`): its id. A coordinate that is not finite raises `BuildError`.

```python
sketch.add_line(a: int, b: int) -> int
```
A line from the point `a` to the point `b`: its id. Refused for ids that are not two distinct points.

```python
sketch.add_circle(centre: int, r: float) -> int
```
A circle of radius `r` about the point `centre`: its id. Refused for a radius that is not positive and finite.

```python
sketch.add_arc(centre: int, start: int, end: int) -> int
```
A counter-clockwise arc about the point `centre` from the point `start` to the point `end`: its id. Its radius is `start`'s distance from `centre`; `end` is held on that circle by the solve, not moved there now. The three must be different points.

```python
sketch.add_bezier(start: int, c1: Point2, c2: Point2, to: Point2) -> int
```
A cubic Bezier free curve from the point `start` through the controls `c1` and `c2` (each an (x, y) pair) to a new end point at `to`: its id. The curve owns its control and end points (`Sketch.ends()` lists them), which constraints and drags move like any other point.

```python
sketch.add_conic(start: int, control: Point2, to: Point2, weight: float) -> int
```
A rational quadratic (conic) free curve from the point `start` with the control `control` of `weight` to a new end point at `to`: its id. A weight below 1 is an ellipse's arc, 1 a parabola, above 1 a hyperbola.

```python
sketch.add_nurbs(start: int, points: Iterable[Point2], knots: Iterable[float], degree: int = 3, weights: Iterable[float] | None = None) -> int
```
A NURBS free curve of `degree` (3 by default) from the point `start` through the control `points` after it, on `knots`: its id. `weights` is `None` for a plain B-spline, or one per control point counting the start (one more than `points` holds); any other count, a negative degree, or knots that do not fit the points and the degree, raises `BuildError`.

```python
sketch.add_rect_at(a: Point2, b: Point2) -> tuple[list[int], list[int]]
```
The rectangle with opposite corners `a` and `b`, as two lists: its four corner points, counter-clockwise from `a`, and its four sides (side `i` runs from corner `i` to corner `i + 1`). Its sides come held level and plumb by two horizontal and two vertical constraints, so a fix and two lengths constrain it fully.

```python
sketch.add_circle_at(centre: Point2, r: float) -> tuple[int, int]
```
A circle of radius `r` about a new point at `centre`, as two ids: the centre point and the circle — `Sketch.add_point()` and `Sketch.add_circle()` in one call. A centre that is not finite or a radius that is not positive and finite is refused, the sketch as it was.

```python
sketch.add_arc_at(centre: Point2, start: Point2, end: Point2) -> tuple[int, int, int, int]
```
A counter-clockwise arc about a new point at `centre` from a new point at `start` to a new point at `end`, as four ids: the centre, start and end points and the arc — three `Sketch.add_point()` calls and `Sketch.add_arc()` in one. The ends need not be equidistant from the centre yet: the solver makes them so. A point that is not finite, or two of the three at one place, is refused, the sketch as it was.

```python
sketch.add_ellipse(centre: int, major: int, minor: int) -> int
```
An ellipse about the point `centre`: the point `major` ends its major radius, the point `minor` its minor radius, held square to the major by the solver. Its id. `Sketch.major_radius()` and `Sketch.minor_radius()` dimension it.

```python
sketch.add_elliptical_arc(centre: int, major: int, minor: int, start: int, end: int) -> int
```
An elliptical arc on the ellipse of `centre`, `major` and `minor` (as `Sketch.add_ellipse()`), counter-clockwise from the point `start` to the point `end`, both held on the ellipse. Its id.

```python
sketch.add_fitted_spline(points: 'Iterable[int]', start_handle: 'int | None' = None, end_handle: 'int | None' = None) -> int
```
A fitted spline: a cubic through the points `points` (at least two) in order, each a sketch point to constrain or drag, with a tangent handle point at either end (`start_handle`, `end_handle`; `None` for a natural end): the curve leaves its first point toward the start handle and arrives at its last from the end handle. `Sketch.tangent_at_end()` holds an end with a handle tangent to another curve, `Sketch.smooth()` curvature-continuous too. Its id.

```python
sketch.add_text(anchor: int, top: int, text: str, font: 'str | None' = None) -> int
```
A line of text from the point `anchor` (its baseline's start) with the point `top` above it: their distance is the text's height (a capital's), their direction its up, so constraints on the two points place, size and turn it. `font` is a family (`"DejaVu Sans:style=Bold"`), a font file, or `None` for the bundled Liberation Sans. Its glyphs join `Sketch.profiles()` as closed loops. Its id.

```python
sketch.add_ellipse_at(centre: Point2, major: Point2, minor: float) -> tuple[int, int, int, int]
```
An ellipse about a new point at `centre` whose major radius runs to a new point at `major`, with minor radius `minor` square to it on its left: the centre, major and minor points and the ellipse, as four ids. A point that is not finite, `major` at `centre`, or `minor` not positive is refused, the sketch as it was.

```python
sketch.add_elliptical_arc_at(centre: Point2, major: Point2, minor: float, start: Point2, end: Point2) -> tuple[int, int, int, int, int, int]
```
An elliptical arc on `Sketch.add_ellipse_at()`'s ellipse, counter-clockwise from `start` to `end` (each projected onto the ellipse): the centre, major, minor, start and end points and the arc, as six ids.

```python
sketch.add_fitted_spline_at(points: 'Iterable[Point2]', start_handle: 'Point2 | None' = None, end_handle: 'Point2 | None' = None) -> tuple[int, int | None, int | None, list[int]]
```
A fitted spline through new points at `points` (at least two), with tangent handles at new points `start_handle` and `end_handle` (`None` for a natural end): the spline, the two handles (`None` where absent) and the through points.

```python
sketch.add_text_at(anchor: Point2, size: float, text: str, angle: float = 0.0, font: 'str | None' = None) -> tuple[int, int, int]
```
A line of text at a new anchor point `anchor`, `size` tall (a capital's height), its baseline turned `angle` radians counter-clockwise from x, in `font` (`None`: the bundled one): the anchor and top points and the text, as three ids.

```python
sketch.add_equation_curve_at(x: str, y: str, t: 'tuple[float, float]' = (0.0, 1.0), params: 'dict[str, float | str] | None' = None, var: str = 't', tolerance: float = 0.0001) -> tuple[int, int, int]
```
A rigid curve from the formulas `x` and `y` over `t`, text in the expression language `NurbsCurve.from_equation()` reads (angles in radians: `cos(2 * pi * t)` is one turn over `t` from 0 to 1), fitted within `tolerance`. `params` gives the other names the formulas read, each a number or `"=expression"` text over the sketch's parameters, read again before every solve. Constraints move and turn the curve but never bend it; it is saved with the sketch. Returns its start and end points and the curve, as three ids. A formula that does not parse or fails at some `t` is refused, the sketch as it was.

```python
sketch.add_parabola(vertex: int, focus: int, start: int, end: int) -> int
```
A piece of the parabola with vertex `vertex` and focus `focus`, from the point `start` to the point `end` (four different points), both held on the parabola: one exact conic. Its id.

```python
sketch.add_text_box(corner: int, opposite: int, text: str, font: 'str | None' = None, height: float = 1.0, halign: str = 'left', valign: str = 'top') -> int
```
Text in lines inside the box with corners at the points `corner` and `opposite` (square to the sketch's axes), set in `font` (`None`: the bundled Liberation Sans) at capital height `height`: each newline starts a paragraph, words wrap to the box's width, and the lines sit in the box as `halign` (`"left"`, `"centre"`, `"right"`) and `valign` (`"top"`, `"middle"`, `"bottom"`) say. Its glyphs join `Sketch.profiles()` and follow the corners. Its id.

```python
sketch.add_text_path(curve: int, text: str, font: 'str | None' = None, height: float = 1.0, fit: bool = False) -> int
```
Text set in `font` at capital height `height` along the sketch curve `curve` (a line, an arc, a circle, an ellipse, a spline, a parabola...), on its left: from the curve's start at the font's own spacing, or with `fit` spread over the whole curve. Each glyph is moved and turned whole, its middle on the curve. Its glyphs join `Sketch.profiles()`; it follows the curve, which cannot be removed while the text is on it. Its id.

```python
sketch.add_image(origin: int, along: int, rgba: bytes, width: int, height: int) -> int
```
A reference image `width` x `height` pixels (`rgba`: four bytes a pixel, rows top first) with its bottom edge from the point `origin` to the point `along` and its height in proportion: never in a profile, saved in the sketch's JSON. Show it in the View with its `show_image` at `Sketch.image_corners()`. Its id.

```python
sketch.image_size(id: int) -> tuple[int, int]
```
The image `id`'s width and height in pixels.

```python
sketch.image_rgba(id: int) -> bytes
```
The image `id`'s pixels: four bytes each, rows top first.

```python
sketch.image_corners(id: int, frame: 'FrameLike') -> list[float]
```
The image `id`'s four corners in space on the plane of `frame` — bottom-left, bottom-right, top-right, top-left, twelve numbers — as the View's `show_image` places a reference image.

```python
sketch.define_block(name: str, entities: 'Iterable[int]', base: int) -> int
```
A block named `name` (no other block's) of the entities `entities` about the point `base`: they stay where they are, the definition every instance copies. Its id. A surface, an image or a text on a curve among them is refused.

```python
sketch.insert_block(block: int, x: float, y: float, angle: float = 0.0) -> list[int]
```
An instance of `block` with its base at (`x`, `y`) turned `angle` radians, solved: its insertion point, its direction point and a copy of each of the definition's entities in order. Each copied point is held to its original by `Sketch.placed()`, so the definition's edits flow to every instance, and moving the two placement points moves and turns the instance (hold them — fix or dimension them — to keep it in place).

```python
sketch.blocks() -> list[int]
```
The live blocks' ids, in the order they were defined.

```python
sketch.block_name(block: int) -> str
```
The block `block`'s name.

```python
sketch.block_definition(block: int) -> list[int]
```
The block `block`'s base point, then its entities.

```python
sketch.block_instance_count(block: int) -> int
```
How many instances the block `block` has.

```python
sketch.block_instance(block: int, index: int) -> list[int]
```
The block `block`'s `index`th instance: its insertion point, its direction point and its copies.

```python
sketch.spline_handles(id: int) -> tuple[int | None, int | None]
```
The fitted spline `id`'s two tangent handle points, start then end (`None` where it has none).

```python
sketch.text(id: int) -> str
```
The text entity `id`'s string. Not a text, raises `BuildError`.

```python
sketch.text_font(id: int) -> str
```
The text entity `id`'s font, as given (empty for the bundled one).

```python
sketch.set_text(id: int, text: str) -> None
```
Replaces the text entity `id`'s string; its points stay where they are.

```python
sketch.add_slot_at(a: Point2, b: Point2, width: float) -> SketchSlot
```
A straight slot `width` wide between arc centres at new points `a` and `b`, as a `SketchSlot`: two half-circle caps joined tangent to two sides at shared points, the caps' radii held equal, a construction centreline between the centres. Five degrees of freedom are left: the two centres and the width. A width that is not positive or centres at one place is refused, the sketch as it was.

```python
sketch.add_slot_centre_at(centre: Point2, end: Point2, width: float) -> SketchSlot
```
`Sketch.add_slot_at()`'s slot centred on a new point at `centre` (held at the centreline's midpoint, the `SketchSlot`'s one `points` entry) with one arc centre at `end`.

```python
sketch.add_slot_overall_at(a: Point2, b: Point2, width: float) -> SketchSlot
```
`Sketch.add_slot_at()`'s slot whose caps' tips are new points at `a` and `b` (the `SketchSlot`'s two `points`), each held on the centreline and its cap, so the overall length can be dimensioned. Refused where the tips are not more than a width apart.

```python
sketch.add_arc_slot_at(centre: Point2, start: Point2, end: Point2, width: float) -> SketchArcSlot
```
An arc slot `width` wide whose centreline is the counter-clockwise arc about a new point at `centre` from `start` to `end`, as a `SketchArcSlot`: outer and inner arcs about the centre joined by half-circle caps at the centreline's ends.

```python
sketch.add_arc_slot_through_at(start: Point2, through: Point2, end: Point2, width: float) -> SketchArcSlot
```
`Sketch.add_arc_slot_at()`'s slot with its centreline the arc from `start` through `through` to `end`. Three points in a line are refused.

```python
sketch.add_circle_two_tangents(a: int, b: int, r: float, hint: Point2) -> SketchTangentCircle
```
A circle of radius `r` tangent to the curves `a` and `b` (lines, taken as infinite, circles or arcs) on the sides of them the point `hint` is on — left or right of a line, inside or outside a circle — as a `SketchTangentCircle`, held by two tangent constraints and a driving radius dimension. No such circle near the hint is refused, the sketch as it was.

```python
sketch.add_circle_three_tangents(a: int, b: int, c: int, hint: Point2) -> SketchTangentCircle
```
The circle tangent to the curves `a`, `b` and `c` on the sides of them `hint` is on, as a `SketchTangentCircle` held by three tangent constraints.

```python
sketch.split(curve: int, at: Point2) -> tuple[int, int]
```
Cuts the line, arc or elliptical arc `curve` in two at the point on it nearest `at`, inside it: the curve keeps its id from its start to the new point, a new piece runs on to its end. Two line pieces are held collinear; a fix is copied to the new piece; a length, equal length or midpoint on the curve is removed; a tangent or smooth join at its end moves to the new piece. The new joint point and the new piece.

```python
sketch.break_curve(curve: int, near: Point2) -> list[int]
```
Breaks the line, arc or circle `curve` where the curves crossing it either side of the point picked at `near` cross it: the pieces, in order along it. A circle needs two crossings and becomes two arcs. Each new end is held on the curve that crossed there. Nothing crossing it is refused. (C's `cadaclysm_blacksmith_sketch_break`.)

```python
sketch.trim(curve: int, near: Point2) -> list[int]
```
Takes away the stretch of the line, arc or circle `curve` picked at `near`, from the crossing before it to the crossing after it (or the curve's end where there is none): the pieces left, in order along it. What is left keeps the constraints that still describe it, each new end held on the curve that crossed there. A curve nothing crosses goes whole, as does a circle crossed once.

```python
sketch.extend(curve: int, end: str = 'end') -> tuple[int, int, int]
```
Runs the line or arc `curve` on from its `end` (`"start"` or `"end"`, the default) along its line or round its circle to the nearest curve ahead, the end held there: the moved end point, the curve it reached and the constraint holding it. Nothing ahead is refused.

```python
sketch.offset(curves: 'Iterable[int]', distance: float, two_sided: bool = False) -> SketchOffset
```
Copies the chain `curves` — lines and arcs joined end to end, in order, or one circle — `distance` to the left of its travel (negative: to its right; a circle runs counter-clockwise, so positive is inward), or to both sides with `two_sided`, as a `SketchOffset`. Each line copy is held parallel to its source and each arc copy about its source's centre; copies meet where the chain's curves meet (a sharp corner at the copies' crossing, a smooth one tangent again); an open chain's copied ends are held square to the source by construction connectors. One dimension holds the distance, named `offset1` (`offset2`, ...), and every other offset dimension reads it, so `Sketch.set_value()` on it moves every copy.

```python
sketch.kind(id: int) -> str
```
The kind of entity `id`: `"point"`, `"line"`, `"circle"`, `"arc"`, `"free_curve"`, `"ellipse"`, `"elliptical_arc"`, `"fitted_spline"`, `"text"`, `"equation_curve"`, `"parabola"`, `"surface"`, `"text_box"`, `"text_path"` or `"image"`. An unknown or removed id raises `BuildError`.

```python
sketch.entities() -> list[int]
```
The live entity ids, ascending.

```python
sketch.point(id: int) -> tuple[float, float]
```
The point `id`'s position, as an (x, y) pair. Not a point, raises `BuildError`.

```python
sketch.set_point(id: int, x: float, y: float) -> None
```
Moves the point `id` to (`x`, `y`) without solving — a raw write, as loading a saved sketch does.

```python
sketch.radius(id: int) -> float
```
The radius of the circle or arc `id`. (The RADIUS dimension is `Sketch.radius_of()`.)

```python
sketch.set_radius(id: int, r: float) -> None
```
Sets the circle `id`'s radius to `r` without solving. Refused for an arc, whose radius its points set, and for a radius that is not positive and finite.

```python
sketch.centre(id: int) -> int
```
The centre point of the circle or arc `id`.

```python
sketch.ends(id: int) -> list[int]
```
The points entity `id` runs between: a line's `[a, b]`, an arc's `[start, end]`, a free curve's `[start, controls..., end]`, an ellipse's `[centre, major, minor]`, an elliptical arc's `[centre, major, minor, start, end]`, a fitted spline's through points, a text's `[anchor, top]`, a parabola's `[vertex, focus, start, end]`, a text box's two corners, an image's `[origin, along]`, a text on a curve's `[curve]`. Refused for a point, a circle or a surface.

```python
sketch.set_construction(id: int, on: bool = True) -> None
```
Marks entity `id` as construction geometry (`on`, the default) or back: still solved and constrained, but never part of `Sketch.profiles()` or `Sketch.open_chains()`.

```python
sketch.is_construction(id: int) -> bool
```
Whether entity `id` is construction geometry (`False` for an unknown id).

```python
sketch.is_reference(id: int) -> bool
```
Whether entity `id` is a reference copy of another sketch's, made by `Sketch.reference()` (`False` for an unknown id).

```python
sketch.remove_entity(id: int) -> list[int]
```
Removes entity `id`, each of its points no other entity uses, and every constraint on any of them: the removed constraint ids, ascending. A point a line, circle, arc or curve still uses is refused, raises `BuildError` naming those entities. Nothing is solved.

```python
sketch.reference(other: Sketch, entity: int) -> int
```
A fixed construction copy of `other`'s entity `entity` in this sketch, its id: something to dimension against that this sketch's solve never moves. `Sketch.update_reference()` re-reads it. `other` must be a different sketch.

```python
sketch.update_reference(id: int, other: Sketch) -> SolveReport
```
Re-reads the reference `id` from `other` (where `other`'s solve has moved it) and re-solves this sketch, as a `SolveReport`.

```python
sketch.project_edges(solid: 'Solid', edges: 'Iterable[int | Edge]', frame: 'FrameLike', construction: bool = False) -> list[int]
```
`solid`'s `edges` projected onto the plane of `frame` — this sketch's plane in space (origin, x, y; the normal is x × y) — as fixed geometry, one entity id an edge, in order. A line stays a line (a point where it runs along the normal); a circle or an ellipse is a circle or an arc where it lies parallel to the sketch, a line where it stands square to it, else an ellipse or an elliptical arc; a NURBS is a NURBS on its projected control points — all exact. Fixed entities stay where they are and are constrained and dimensioned against like references (`Sketch.is_reference()` is true); they bound profiles unless `construction`. All or nothing: an edge past the end or with no exact curve, or a frame with x and y parallel, raises `BuildError`.

```python
sketch.project_faces(solid: 'Solid', faces: 'Iterable[int]', frame: 'FrameLike', construction: bool = False) -> list[int]
```
Every boundary edge of `solid`'s `faces` — an edge two of them share once, in the edge table's order — projected as `Sketch.project_edges()` projects them.

```python
sketch.intersect_plane(solid: 'Solid', frame: 'FrameLike', construction: bool = False, tolerance: 'float | None' = 0.0) -> list[int]
```
Where the plane of `frame` cuts `solid`, as fixed geometry: each section curve split at its corners, each piece a line where it is straight, a circle or an arc where it lies on one, else a NURBS. `tolerance` 0 or `None`: the solid's own. A plane missing the solid adds nothing (an empty list).

```python
sketch.reference_face(solid: 'Solid', face: int, frame: 'FrameLike') -> int
```
The face `face` of `solid` as a fixed surface entity in the plane of `frame` (this sketch's plane in space), for `Sketch.on_surface()`, `Sketch.parallel_to_surface()`, `Sketch.perpendicular_to_surface()` and `Sketch.surface_distance()` to hold points and lines against: a planar, cylindrical, conical, spherical or toroidal face. Its id. Another kind of face raises `BuildError`.

```python
sketch.project_silhouette(solid: 'Solid', frame: 'FrameLike', faces: 'Iterable[int] | None' = None, construction: bool = False, tolerance: 'float | None' = None) -> list[int]
```
The outline of `solid` — of its `faces`, or every face — seen along the normal of `frame`: where each face turns away from the eye, projected onto the plane as fixed geometry (lines and circles where the surface gives them exactly, else the outline's polyline within `tolerance`, `None` for the solid's own). A body of flat faces has none (an empty list).

```python
sketch.pierce_edges(solid: 'Solid', edges: 'Iterable[int | Edge]', frame: 'FrameLike') -> list[int]
```
Where each of `solid`'s `edges` passes through the plane of `frame`, as fixed points (construction), every crossing in order along each edge: an edge missing the plane or lying in it gives none.

```python
sketch.coincident(a: int, b: int) -> int
```
The points `a` and `b` at one place. Each constraint method returns the new constraint's id, and refuses one that conflicts with the sketch, raises `BuildError`.

```python
sketch.point_on_line(point: int, line: int) -> int
```
The point `point` on the line `line`, taken as infinite.

```python
sketch.point_on_circle(point: int, circle: int) -> int
```
The point `point` on the circle `circle`, or on an arc's whole circle.

```python
sketch.horizontal(a: int, b: int) -> int
```
The points `a` and `b` level with each other (one y).

```python
sketch.vertical(a: int, b: int) -> int
```
The points `a` and `b` one above the other (one x).

```python
sketch.parallel(a: int, b: int) -> int
```
The lines `a` and `b` parallel, either way round.

```python
sketch.perpendicular(a: int, b: int) -> int
```
The lines `a` and `b` at right angles.

```python
sketch.collinear(a: int, b: int) -> int
```
Line `b`'s two ends on line `a`, taken as infinite.

```python
sketch.tangent(a: int, b: int, sense: str = 'auto') -> int
```
A line and a circle or arc, or two circles or arcs, tangent; `sense` picks the side (`"auto"`: the side they are on now). Where the two meet end to end — the ends one point, or held together by a coincident when the tangent is added — it is held at that joint instead, their directions there running on smoothly, and `sense` plays no part (`Sketch.is_joint_tangent()`).

```python
sketch.tangent_at_end(curve: int, other: int, end: str = 'start') -> int
```
The free curve `curve`'s handle at its `end` (`"start"` or `"end"`) along `other` when that is a line, or square to its radius at the curve's end when it is a circle or an arc.

```python
sketch.concentric(a: int, b: int) -> int
```
The circles or arcs `a` and `b` about one centre.

```python
sketch.equal_length(a: int, b: int) -> int
```
The lines `a` and `b` the same length.

```python
sketch.equal_radius(a: int, b: int) -> int
```
The circles or arcs `a` and `b` the same radius.

```python
sketch.midpoint(point: int, line: int) -> int
```
The point `point` at the middle of the line `line`.

```python
sketch.symmetric(a: int, b: int, about: int) -> int
```
The points `a` and `b` mirror images of each other across the line `about`.

```python
sketch.fix(entity: int) -> int
```
Every parameter of `entity` held where it is now: a point's position, a circle's centre and radius, ...

```python
sketch.distance(a: int, b: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The points `a` and `b` `value` apart. Every dimension takes `driving`: `True` (the default) sets the geometry, `False` only reports what it measures (`Sketch.measure()`), never conflicting. Every dimension's `value` is a number or an `"=expression"` (which drives: it reads sketch parameters and named dimensions, and is evaluated again before every solve), and an optional `name` names the dimension for other expressions to read.

```python
sketch.point_line_distance(point: int, line: int, value: 'float | str', driving: bool = True, sense: str = 'auto', name: 'str | None' = None) -> int
```
The point `point` `value` from the line `line` (taken as infinite), on the side `sense` says.

```python
sketch.line_distance(a: int, b: int, value: 'float | str', driving: bool = True, sense: str = 'auto', name: 'str | None' = None) -> int
```
Line `b`'s start `value` from line `a`, on the side `sense` says — with `Sketch.parallel()`, the gap between two lines. It is measured from the second line's start point, not from the line as a whole.

```python
sketch.circle_line_distance(circle: int, line: int, value: 'float | str', driving: bool = True, sense: str = 'auto', name: 'str | None' = None) -> int
```
The circle `circle`'s rim `value` from the line `line` (its centre's distance less the radius), on the side `sense` says.

```python
sketch.circle_distance(a: int, b: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The circles `a` and `b` `value` apart rim to rim: their centres' distance less both radii, negative where they overlap.

```python
sketch.horizontal_distance(a: int, b: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
`b`'s x less `a`'s, signed, equal to `value`.

```python
sketch.vertical_distance(a: int, b: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
`b`'s y less `a`'s, signed, equal to `value`.

```python
sketch.length(line: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The line `line` `value` long.

```python
sketch.angle(a: int, b: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The angle counter-clockwise from line `a`'s direction to line `b`'s: `value` radians, as a number or an `"=expression"` (`"=deg(30)"` for thirty degrees).

```python
sketch.radius_of(circle: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The circle or arc `circle`'s radius `value`: the RADIUS dimension, kind `"radius"`, named apart from `Sketch.radius()`, which reads a radius.

```python
sketch.diameter(circle: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The circle or arc `circle`'s diameter `value`.

```python
sketch.smooth(a: int, b: int) -> int
```
Two curves joined end to end with matching tangent and curvature (G2): each a line, an arc or a free curve, at least one a free curve, meeting at an end (one point, or held together by a coincident). A free curve must be clamped at that end; two arcs, or a line and an arc, are refused, as there is no curvature to match. Kind `"smooth"`.

```python
sketch.translated(a: int, b: int, from_: int, to: int) -> int
```
The point `b` held at the point `a` moved by the step from the point `from_` to the point `to` (`b - a = to - from_`): what a rectangular pattern holds each copied point with. Kind `"translated"`.

```python
sketch.rotated(a: int, b: int, centre: int, from_: int, to: int) -> int
```
The point `b` held at the point `a` turned about the point `centre` by the turn that takes `from_` to `to`: what a circular pattern holds each copied point with. `from_` or `to` the same point as `centre` is refused. Kind `"rotated"`.

```python
sketch.concentric_distance(a: int, b: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The circles or arcs `a` and `b` held concentric, `b`'s radius less `a`'s at `value` (signed: a negative value puts `b` inside): Fusion's concentric-circle dimension, and what `Sketch.offset()` holds an arc's copy with.

```python
sketch.major_radius(ellipse: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The ellipse or elliptical arc `ellipse`'s major radius `value`.

```python
sketch.minor_radius(ellipse: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The ellipse or elliptical arc `ellipse`'s minor radius `value`.

```python
sketch.on_surface(entity: int, surface: int) -> int
```
The point `entity` on the model surface `surface` (a `Sketch.reference_face()`), or the line `entity`'s both ends on a planar one: the line lies in the face's plane. A point on a curved face sits where the sketch plane cuts it. Kind `"on_surface"`.

```python
sketch.parallel_to_surface(line: int, surface: int) -> int
```
The line `line` parallel to the planar surface `surface`: its direction square to the face's normal. A face parallel to the sketch plane is refused (every line is parallel to it). Kind `"parallel_to_surface"`.

```python
sketch.perpendicular_to_surface(line: int, surface: int) -> int
```
The line `line` along the planar surface `surface`'s normal as the sketch plane sees it — square to the face itself where the face stands square to the sketch plane. Kind `"perpendicular_to_surface"`.

```python
sketch.surface_distance(entity: int, surface: int, value: 'float | str', driving: bool = True, sense: str = 'auto', name: 'str | None' = None) -> int
```
The point `entity` `value` from the model surface `surface`, or the line `entity` (both its ends, so held parallel) from a planar one, on the side `sense` says (`"auto"`: the side it is on now; `"positive"` is along a plane's normal, outside a curved face). Fusion's point-to-surface and line-to-planar-surface dimensions.

```python
sketch.centreline_distance(point: int, axis: int, value: 'float | str', driving: bool = True, sense: str = 'auto', name: 'str | None' = None) -> int
```
Twice the point `point`'s distance from the line `axis`: the diameter a revolve about that axis gives it (FeatureScript's centreline dimension, Fusion's linear diameter), on the side `sense` says.

```python
sketch.rho(conic: int, value: 'float | str', driving: bool = True, name: 'str | None' = None) -> int
```
The conic free curve `conic`'s shape, `w / (1 + w)` of its weight `w`, at `value` between 0 and 1: below 1/2 a piece of an ellipse, 1/2 a parabola, above a hyperbola. It sets the weight before every solve, so an expression can drive it.

```python
sketch.tangent_distance(entity: int, circle: int, value: 'float | str', driving: bool = True, sense: str = 'positive', name: 'str | None' = None) -> int
```
The point or line `entity`'s distance to the circle or arc `circle`'s near tangent (`sense` `"positive"`, the default) or far tangent (`"negative"`): `|p - c| -/+ r` for a point, the line's distance from the centre `-/+ r` for a line. Fusion's tangent distance dimension.

```python
sketch.placed(a: int, b: int, base: int, at: int, dir: int) -> int
```
The point `b` held at the point `a` moved from the point `base` to the point `at` and turned by the direction from `at` to `dir`: what a block instance holds each copied point with. Kind `"placed"`.

```python
sketch.add_polygon_at(centre: Point2, vertex: Point2, sides: 'int | str') -> Polygon
```
A regular polygon of `sides` (3 to 1024) about `centre`, its corner 0 at `vertex`, as a `Polygon`: the sides held equal, with a construction circumcircle through the corners and a construction incircle tangent to side 0, both about the one centre point. Four degrees of freedom are left (centre, size, rotation); dimension either circle to size it. `centre` and `vertex` must be apart. A refusal leaves the sketch as it was. `sides` may be an `"=expression"` (see Sketches); the polygon is kept as a feature, its id in `feature`.

```python
sketch.chamfer(a: int, b: int, da: float, db: float) -> Chamfer
```
Cuts the corner where the lines `a` and `b` meet, `da` along `a` and `db` along `b` from the corner, as a `Chamfer`. The two lines are trimmed to the new ends and a new line joins them; the old corner stays as a construction point (the virtual sharp, on both lines) with the two distances as driving dimensions, so the degrees of freedom are unchanged. The lines must meet at an end and not be parallel, neither a reference, each distance positive and shorter than its line, and no tangent or smooth held at that end. A length dimension on a trimmed line now measures the trimmed line. A refusal, or a solve that fails, leaves the sketch as it was.

```python
sketch.chamfer_angle(a: int, b: int, da: float, angle: float) -> Chamfer
```
As `Sketch.chamfer()`, with `da` along `a` and `angle` (radians) the interior angle at the new point on `a` between `a` and the chamfer; the second dimension is that angle. The angle must leave a chamfer shorter than `b` allows.

```python
sketch.fillet(a: int, b: int, radius: 'float | str') -> SketchFillet
```
Rounds the corner where the lines `a` and `b` meet with an arc of `radius` tangent to both, as a `SketchFillet`. Each line is trimmed back to its tangent point and the arc runs between them, held by a tangent at each joint and sized by a driving radius dimension, so `set_value` on it re-solves the corner; the old corner stays as a construction point (the virtual sharp, on both lines), and the degrees of freedom are unchanged. `radius` may be an `"=expression"` (see Sketches). The lines must meet at an end and not be parallel, neither a reference, the radius positive with both tangent points inside their lines, and no tangent or smooth held at that end. A refusal, or a solve that fails, leaves the sketch as it was.

```python
sketch.pattern_rectangular(entities, d1: Point2, n1: 'int | str', d2: Point2 = (0, 0), n2: 'int | str' = 1) -> SketchPattern
```
Copies `entities` (any kinds) into a grid of `n1` by `n2` instances, the source counted, `d1` and `d2` each an (x, y) step, as a `SketchPattern`. Each copied point is held to the one before it by `Sketch.translated()`; the first step along each direction is set by driving horizontal and vertical distances, so `set_value` on one respaces the whole grid and a fully constrained sketch stays so. Construction flags are copied. `n1`, `n2` at least 1, `n1 * n2` at least 2 and at most 10 000 instances; an entity dead or given twice is refused, and the sketch left as it was. Either count may be an `"=expression"` (see Sketches).

```python
sketch.pattern_circular(entities, centre: int, count: 'int | str', step: 'float | str') -> SketchPattern
```
Copies `entities` round the point `centre`: `count` instances (at least 2, the source counted), each turned `step` radians counter-clockwise from the last, as a `SketchPattern`. Each copied point is held by `Sketch.rotated()`; two construction lines from the centre and a driving angle dimension carry the step, so `set_value` on it respaces the copies. A first point of the source on `centre`, or a step of 0, is refused and the sketch left as it was. `count` may be an `"=expression"` and `step` one in radians, which the angle dimension then holds: `pattern_circular([hole], centre, "=holes", "=deg(360) / holes")` keeps the copies spread round the whole circle as `holes` changes (see Sketches).

```python
sketch.mirror(entities, line: int) -> SketchMirror
```
Copies `entities` (any kinds) reflected across the line `line`, as a `SketchMirror`. Each copied point is held to its source by `Sketch.symmetric()` about the line, a copied circle or arc by `Sketch.equal_radius()`; a point on the line is shared, not copied, and held by `Sketch.point_on_line()` unless it is one of the line's ends. Construction flags are copied and the sketch is solved. `line` must be a line and not among `entities`; a refusal leaves the sketch as it was.

```python
sketch.features() -> list[int]
```
The live features' ids, in the order they were made: every pattern and polygon, until a removal of one of its entities dissolves it (its copies and constraints stay, as plain geometry).

```python
sketch.feature_kind(feature: int) -> str
```
The kind of feature `id`: `"circular"`, `"rectangular"` or `"polygon"`. An unknown id raises `BuildError`.

```python
sketch.feature(feature: int) -> SketchPattern | Polygon
```
Feature `id` as it is now, as its verb returned it: a `SketchPattern` or a `Polygon`, its copies, corners and sides those of its current counts. An unknown id raises `BuildError`.

```python
sketch.count(feature: int, which: int = 0) -> int
```
Feature `id`'s count now: `which` 0 is a circular pattern's instances, a polygon's sides or a rectangular pattern's `n1`; 1 is a rectangular pattern's `n2`. An unknown feature or count raises `BuildError`.

```python
sketch.count_expression(feature: int, which: int = 0) -> str | None
```
A count's expression, without its `=`; `None` when it is a number. An unknown feature or count raises `BuildError`.

```python
sketch.set_count(feature: int, which: int, value: 'int | str') -> SolveReport
```
Sets a count (`which` as `Sketch.count()`) to a number or an `"=expression"` and re-solves, as a `SolveReport`. A change rebuilds the copies (see Sketches); a refusal leaves the sketch as it was.

```python
sketch.auto_constrain(tolerance: float = 0.0, dimensions: bool = False) -> list[int]
```
Adds the constraints the geometry already satisfies within `tolerance` (0 or `None` takes 1e-6 of the sketch's extent), as the new constraint ids, ascending: coincident ends, horizontal and vertical lines, tangents at joined ends, parallel, perpendicular, concentric, equal radius and length, midpoints and points on lines and circles. A candidate is kept only where it removes a degree of freedom without being redundant or conflicting. With `dimensions`, driving dimensions at the measured values follow (radii, lengths, angles, an anchor and the distances to it) until nothing is left free. One diagnosis runs per candidate: fine for hand-sized sketches. A failed solve leaves the sketch as it was.

```python
sketch.constraints() -> list[int]
```
The live constraint ids, ascending.

```python
sketch.constraint_kind(id: int) -> str
```
The kind of constraint `id`, e.g. `"point_line_distance"`. An unknown or removed id raises `BuildError`.

```python
sketch.constraint_refs(id: int) -> list[int]
```
The entity ids constraint `id` was made on, in the order they were given.

```python
sketch.constraint_value(id: int) -> float | None
```
The value of the dimension `id`; `None` for a constraint that is not a dimension. An unknown id raises `BuildError`.

```python
sketch.constraint_driving(id: int) -> bool
```
Whether the dimension `id` drives the geometry; `False` for a constraint that is not a dimension. An unknown id raises `BuildError`.

```python
sketch.constraint_sense(id: int) -> str
```
The sense of constraint `id` as the sketch holds it, `"auto"` resolved to the side it took; `"auto"` for a kind without one.

```python
sketch.constraint_end(id: int) -> str
```
The end (`"start"` or `"end"`) of the free curve a `Sketch.tangent_at_end()` constraint `id` holds; `"start"` for a kind without one. An unknown id raises `BuildError`.

```python
sketch.is_joint_tangent(id: int) -> bool
```
Whether the tangent `id` is held at a joint (two curves meeting end to end) rather than as a touch; `False` for any other constraint.

```python
sketch.remove(id: int) -> None
```
Removes the constraint `id`. Nothing is solved; a joint tangent the removed coincident held goes back to a touch.

```python
sketch.set_value(id: int, value: float) -> SolveReport
```
Sets the dimension `id` to `value` and re-solves, as a `SolveReport`. One that will not converge is refused, raises `BuildError`, and the sketch is left as it was.

```python
sketch.set_driving(id: int, driving: bool) -> SolveReport
```
Makes the dimension `id` drive the geometry (`True`) or only report it, and re-solves, as a `SolveReport`. Made driving, it first takes the value it measures now, so nothing moves; one that would conflict is refused and the sketch left as it was.

```python
sketch.set_dimension_name(id: int, name: 'str | None') -> None
```
Names the dimension `id` so expressions can read it; `None` takes its name away. A name is an identifier, not a unit or a function name, unique among the sketch's dimensions and parameters. A name an expression already reads is changed with `Sketch.rename()`, not here.

```python
sketch.dimension_name(id: int) -> str | None
```
The name of the dimension `id`; `None` when it has none or is not a dimension. An unknown id raises `BuildError`.

```python
sketch.set_expression(id: int, text: 'str | None') -> SolveReport
```
Gives the driving dimension `id` an expression (the leading `=` optional; `None` clears it, keeping the value) and re-solves, as a `SolveReport`. It is in the sketch's units, an angle in radians (`deg(30)` for thirty degrees), reads sketch parameters and named dimensions, and is evaluated again before every solve. A cycle (`` `d1` and `d2` read each other ``), an unknown name, a driven dimension or a value of the wrong dimension is refused, and the sketch is left as it was.

```python
sketch.expression(id: int) -> str | None
```
The expression of the dimension `id`, without its `=`; `None` when it has none. An unknown id raises `BuildError`.

```python
sketch.set_param(name: str, value: 'float | str') -> SolveReport
```
Sets the sketch parameter `name` to a number or an `"=expression"` and re-solves, as a `SolveReport`. A new name follows `Sketch.set_dimension_name()`'s rules.

Also `sketch.params[name] = value`.

```python
sketch.remove_param(name: str) -> None
```
Takes the sketch parameter `name` away; refused while an expression reads it.

Also `del sketch.params[name]`.

```python
sketch.params: _SketchParams  (property)
```
The sketch parameters in name order, each a number or an expression's text with its `=`: `{"r": 5, "s": "=r * 2"}`.

A mutable mapping: reading asks the sketch, assigning is {{Sketch.set_param}}, `del` is {{Sketch.remove_param}}.

```python
sketch.rename(from_: str, to: str) -> None
```
Renames a dimension or a sketch parameter `from_` to `to`, and every expression that reads it. Nothing is solved. Refused for a `from_` that is not one of the sketch's names, a `to` that is taken or invalid, or one an expression already reads as an outside name.

```python
sketch.save() -> str
```
The sketch as JSON text: its entities (free curves included), its constraints with their names and expressions, and its parameters. An angle's literal value is written in radians.

```python
Sketch.load(text: str) -> Sketch
```
A sketch from `Sketch.save()`'s text, solved. Entities and constraints are numbered in the text's order, so a sketch saved without removals keeps its ids and one saved after removals does not: find its dimensions again by name.

```python
sketch.measure(id: int) -> float
```
What the geometry measures for the dimension `id` right now, driving or not.

```python
sketch.solve() -> SolveReport
```
Solves the sketch, as a `SolveReport`. Each independent part is solved alone, every point moving as little as it can; a part that conflicts or does not converge is put back where it was and named in the report — reported, not raised.

```python
sketch.drag(moves: Mapping[int, Point2]) -> SolveReport
```
Drags each point id in `moves` (a mapping of id to (x, y)) towards its target while the constraints hold, as a pointer drag does, as a `SolveReport`: the dragged points go where they can and everything else moves as little as it can; a fully constrained point stays put. An id that is not a point raises `BuildError`. The moves are sent in ascending id order, whatever order they are given in, and an id given twice is refused where the language can hold one (`sketch_drag: point <id> given twice`).

```python
sketch.diagnose() -> Dof
```
The sketch's degrees of freedom, as a `Dof`: whole and per independent part.

```python
sketch.profiles(tolerance: 'float | None' = 1e-06) -> list[Profile]
```
The closed loops among the solved, non-construction curves, as `Profile` values of exact segments (lines, arcs, the free curves' own shapes); a loop inside another becomes its hole. Ends within `tolerance` (1e-6 by default) join.

```python
sketch.add_region_hatch(at: Point2, pattern: str = 'ANSI31', angle: float = 0.0, scale: float = 1.0, pat: 'str | None' = None) -> int
```
Hatches the closed region round `at` (SOLIDWORKS `CreateRegionHatch`): the smallest closed profile holding the point, its islands left clear; `pattern`, `angle`, `scale` and `pat` as `Profile.hatch()`. Returns its index. The region is found when the hatch is read, so it follows the sketch as it is solved and dragged; an angle not finite or a scale not positive raises `BuildError`.

```python
sketch.add_boundary_hatch(curves: 'Iterable[int]', pattern: str = 'ANSI31', angle: float = 0.0, scale: float = 1.0, pat: 'str | None' = None) -> int
```
Hatches the region the closed loops of `curves` make (SOLIDWORKS `CreateBoundaryHatch`), nested loops as holes; otherwise as `Sketch.add_region_hatch()`. An id that is not a live curve raises `BuildError`.

```python
sketch.hatch_count() -> int
```
How many hatches the sketch holds.

```python
sketch.hatch(index: int, tolerance: 'float | None' = None) -> Hatch
```
Hatch `index` as it stands now, as a `Hatch` in the sketch plane, ends within `tolerance` joined as `Sketch.profiles()` joins them. A region hatch whose point is in no closed region, or a boundary hatch whose curves close no loop, raises `BuildError`.

```python
sketch.remove_hatch(index: int) -> None
```
Takes hatch `index` away; the ones after it move down one. An index past the last raises `BuildError`.

```python
sketch.open_chains(tolerance: 'float | None' = 1e-06) -> list[Profile]
```
The chains of curves that do not close, as open `Profile` values — sweep paths; ends within `tolerance` join.

### SolveReport

```python
class SolveReport
```

What a `Sketch.solve()`, `Sketch.drag()`, `Sketch.set_value()`, `Sketch.set_driving()` or `Sketch.update_reference()` did, as plain data.

```python
solveReport.status  (attribute)
```
`"converged"`, `"conflicting"` (constraints that cannot all hold) or `"diverged"` (no solution found within the iteration budget). The library hands the number back as a double and every wrapper converts it exactly: a value that is not a whole number in range is an error naming the call, never a status.

```python
solveReport.converged: bool  (property)
```
Whether `status` is `"converged"`.

```python
solveReport.iterations  (attribute)
```
The most solver iterations any one part took (each part is solved alone).

```python
solveReport.max_residual  (attribute)
```
The largest constraint residual left, scaled by the sketch's size; 0 when nothing was left to solve.

```python
solveReport.ids  (attribute)
```
The constraints a conflict ran into, or the worst ones of a diverged solve; empty when it converged.

### Dof

```python
class Dof
```

A sketch's degrees of freedom, as `Sketch.diagnose()` returns them: plain data, read after a solve. A sketch is `"under"` constrained while something can still move, `"full"` when nothing can and nothing fights, `"over"` when constraints fight.

```python
dof.free  (attribute)
```
How many degrees of freedom are left: the unknowns less the rank of the constraint equations. The counts arrive as doubles and are converted exactly: a value that is not a whole number in range is an error naming the call, never a state.

```python
dof.state  (attribute)
```
`"under"`, `"full"` or `"over"`.

```python
dof.redundant  (attribute)
```
The constraint ids already implied by earlier ones — harmless, kept.

```python
dof.conflicting  (attribute)
```
The constraint ids that fight earlier ones.

```python
dof.free_entities  (attribute)
```
The entity ids that can still move, ascending (references never).

```python
dof.parts  (attribute)
```
The independent parts the sketch splits into, as `PartDof` values: each solved, and dragged, alone.

### PartDof

```python
class PartDof
```

One independent part of a diagnosed sketch — constraints and the unknowns they share, solved apart from the rest: one of `Dof.parts`. Plain data.

```python
partDof.params  (attribute)
```
How many unknowns the part has.

```python
partDof.free  (attribute)
```
How many of them stay free.

```python
partDof.state  (attribute)
```
`"under"`, `"full"` or `"over"`.

```python
partDof.constraints  (attribute)
```
The constraint ids in the part, in the order they were added.

```python
partDof.redundant  (attribute)
```
Its constraints already implied by earlier ones.

```python
partDof.conflicting  (attribute)
```
Its constraints that fight earlier ones.

```python
partDof.free_entities  (attribute)
```
Its entities that can still move; a curve whose points lie in two parts may be in both.

### Garment

```python
class Garment
```

A garment: patterns (a closed outline, a fabric, a grain and a seam allowance, placed by a frame), the seams that sew arc-length ranges of two patterns together, and the fabrics, with CLO-compatible parameters — the flat pattern a cloth simulation starts from. Lengths are millimetres in the session API. Patterns, seams and fabrics are named by integer ids, which are never reused. A fabric is twenty numbers in the order of `Garment.FABRIC_FIELDS` (`stretch_warp`, ..., `internal_damping`), and its four `buckling_stiffness_*` are ratios in [0, 1] of the matching bending stiffness, never absolute stiffnesses; a notch kind is `NOTCH_SLIT`, `NOTCH_V`, `NOTCH_T`, `NOTCH_CASTLE` or `NOTCH_U`; an internal line is `LINE`, `FOLD` or `DART`.

A refused call raises the kernel's error with the call's name first (`garment_add_seam: unknown pattern 9`). The lists the library lends are copied before a call returns, so they survive later edits. Close it when done, or let the language's scope do it; see Lifetimes.

A garment also carries what its cloth reads besides the patterns: each piece's simulation settings (frozen, strengthened, under pressure), each fabric's shrinkage, the folds set on fold lines, tacks joining two points, elastics along internal lines or outline stretches, each seam's strength, the saved pins and the saved cloth options; all are unset (off) until set. The setters refuse a value out of its range, an unknown id or a fold on a line that is not a fold line; a tack end or pin off its piece is reported by `Garment.validate()`.

Darts and pleats are edits the garment makes to itself. A dart is a `DART` internal line drawn `a`, apex, `b` (two straight legs, `a` and `b` on the outline, the apex inside the piece): `Garment.close_dart_cut()` cuts it out and sews its legs, `Garment.close_dart_folded()` folds it under with tacks, and `Garment.rotate_dart()` moves it along the outline about its apex. `Garment.add_pleats()` marks knife or box pleats as pre-folded fold lines and top tacks, kept as a pleat group (`Garment.pleats()`, `Garment.remove_pleats()`). Each edit changes the garment in place and leaves it unchanged when refused; the refusal raises `BuildError`, its text naming the refusal and its fault (`garment_rotate_dart: dart refused (InsideDart): ...`). The edited pattern reads back through the usual getters (`Garment.pattern_outline()`, `Garment.pattern_internal()`, `Garment.seams()`, `Garment.tacks()`).

A garment is also a `Document` node's value: `garment.fabric`, `garment.pattern`, `garment.seam`, `garment.tack` and `garment.garment` nodes evaluate to one, read with `Document.result_garment()`. A `garment.pattern` node may set `particle_distance`, its own cloth mesh spacing in the outline's units (unset, the piece meshes at the cloth's `particle_distance`); a garment built with `add_pattern` meshes every piece at the cloth's. The meshes are not graded, so two pieces sewn together may differ in spacing by at most 2x, which keeps every triangle at 15 degrees or more; a wider seam is refused, naming both pieces.

```python
Garment.FABRIC_PARAMS = 20
```
How many numbers a fabric has: 20.

```python
Garment.FABRIC_FIELDS = ('stretch_warp', 'stretch_weft', 'shear_left', 'shear_right', 'bending_warp', 'bending_weft', 'bending_bias_left', 'bending_bias_right', 'buckling_ratio_warp', 'buckling_ratio_weft', 'buckling_ratio_bias_left', 'buckling_ratio_bias_right', 'buckling_stiffness_warp', 'buckling_stiffness_weft', 'buckling_stiffness_bias_left', 'buckling_stiffness_bias_right', 'density', 'thickness', 'friction', 'internal_damping')
```
The names of a fabric's twenty parameters, in order: `stretch_warp`, `stretch_weft`, `shear_left`, `shear_right`, `bending_warp`, `bending_weft`, `bending_bias_left`, `bending_bias_right`, the four `buckling_ratio_*`, the four `buckling_stiffness_*`, `density`, `thickness`, `friction` and `internal_damping`. **Each `buckling_stiffness_*` is a ratio in [0, 1] of the matching bending stiffness, not an absolute stiffness**: a buckled hinge bends with `bending_warp` times `buckling_stiffness_warp` (0.5 halves it), and a value above 1 is an error from `Garment.validate()` that the cloth solver refuses.

```python
Garment.from_aama(text: str) -> Garment
```
A garment read from AAMA DXF `text`: its patterns over one fabric, id 0, called "imported", with all-zero parameters. Each piece keeps its internal lines (layer 8, read as `LINE`s, or `FOLD`s where a mirror line is drawn over them) and its cutouts (layer 11) as holes of the outline that holds them; a cutout inside no piece is dropped. Text that is not AAMA DXF raises `BuildError`.

```python
garment.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

```python
garment.add_fabric(name: str, params: 'Iterable[float] | dict[str, float]') -> int
```
A fabric called `name` with its twenty parameters, as a list in `FABRIC_FIELDS` order or a dict keyed by those names: its id. A negative parameter, or a `buckling_stiffness_*` above 1 (they are ratios of the matching bending stiffness, not stiffnesses), is reported by `Garment.validate()`.

```python
garment.fabric_params(fabric: int) -> list[float]
```
Fabric `fabric`'s twenty parameters, in `FABRIC_FIELDS` order. An unknown id raises `BuildError`.

```python
garment.fabric_name(fabric: int) -> str
```
Fabric `fabric`'s name. An unknown id raises `BuildError`.

```python
garment.fabrics() -> list[int]
```
The live fabric ids, ascending.

```python
garment.add_pattern(name: str, outline: Profile, grain: 'tuple[float, float]', fabric: int, layer: int = 0, allowance: 'float | Iterable[float]' = 0.0) -> int
```
A pattern called `name` over the closed `outline` (its holes are kept), with the `grain` direction (x, y), a `fabric` id, a `layer` (stacking order) and the seam `allowance`: one width for every side, or one per side. Its id. The pattern starts on the origin, flat. An unknown fabric or an allowance count that fits neither raises `BuildError`; a zero grain is reported by `Garment.validate()`.

```python
garment.pattern_name(pattern: int) -> str
```
Pattern `pattern`'s name.

```python
garment.pattern_outline(pattern: int) -> Profile
```
Pattern `pattern`'s outline, as a new `Profile`.

```python
garment.pattern_info(pattern: int) -> tuple[float, float, int, int]
```
Pattern `pattern`'s `(grain_x, grain_y, fabric, layer)`.

```python
garment.pattern_allowance(pattern: int) -> list[float]
```
Pattern `pattern`'s seam allowances, one per side.

```python
garment.pattern_frame(pattern: int) -> tuple[tuple[float, float, float], ...]
```
The frame pattern `pattern` is placed by: its origin, then its x, y and z axes, as four points.

```python
garment.pattern_set_frame(pattern: int, frame) -> None
```
Places pattern `pattern` by `frame`: twelve numbers, the origin then the x, y and z axes.

```python
garment.pattern_set_wrap(pattern: int, wrap: 'Iterable[float] | None') -> None
```
Wraps pattern `pattern` round a cylinder: seven numbers, the axis origin, the axis direction and the radius. `None` clears the wrap.

```python
garment.pattern_add_notch(pattern: int, at: float, kind: int, depth: float) -> None
```
Adds a notch to pattern `pattern` at arc length `at`, of `kind` (`Garment.NOTCH_*`) and `depth`. An arc length outside the outline is reported by `Garment.validate()`; a position or depth that is not finite raises `BuildError`.

```python
garment.pattern_notches(pattern: int) -> list[tuple[float, int, float]]
```
Pattern `pattern`'s notches, as `(at, kind, depth)` triples.

```python
garment.pattern_notch_lines(pattern: int, tolerance: float = 0.01) -> list[list[tuple[float, float]]]
```
Pattern `pattern`'s notches as drawn, in order: each mark one polyline of `(x, y)` points in pattern coordinates, cut inward from the sew line and `depth` deep. A slit is 2 points; a V 3 (2 mm apart at the sew line); a T 4 (the slit, then a 4 mm bar across its inner end); a castle 4 (3 mm wide); a U its sides and a 3 mm-wide half-round end, within `tolerance` (0.01 by default). The widths are the kernel's own choice.

```python
garment.pattern_add_internal(pattern: int, kind: int, path: Profile) -> None
```
Adds an internal line to pattern `pattern`: `kind` (`LINE`, `FOLD` or `DART`), `path` a `Profile` read as an open path: the profile's segments are copied as given (a closed profile keeps its closing segment); holes are ignored.

```python
garment.pattern_internal_count(pattern: int) -> int
```
The number of pattern `pattern`'s internal lines. An unknown pattern raises `BuildError`.

```python
garment.pattern_internal_kind(pattern: int, i: int) -> int
```
Internal line `i` of pattern `pattern`: its kind, `LINE`, `FOLD` or `DART` (0, 1, 2). An unknown pattern or an `i` past the count raises `BuildError`.

```python
garment.pattern_internal(pattern: int, i: int) -> Profile
```
Internal line `i` of pattern `pattern` as a new `Profile` read as an open path: its start and segments, with no closing side and no holes (what `Garment.pattern_add_internal()` takes). An unknown pattern or an `i` past the count raises `BuildError`.

```python
garment.remove_pattern(pattern: int) -> None
```
Removes pattern `pattern` and every seam that names it.

```python
garment.patterns() -> list[int]
```
The live pattern ids, ascending.

```python
garment.add_seam(a: int, a_from: float, a_to: float, b: int, b_from: float, b_to: float, reversed: bool = False) -> int
```
Sews pattern `a` between arc lengths `a_from` and `a_to` to pattern `b` between `b_from` and `b_to`, `reversed` when one runs against the other: its id. An unknown pattern raises `BuildError`.

```python
garment.add_seam_loops(a: int, a_from: float, a_to: float, a_loop: int, b: int, b_from: float, b_to: float, b_loop: int, reversed: bool = False) -> int
```
`Garment.add_seam()` with each range on a loop of its pattern: `a_loop` and `b_loop` are 0 for the outer loop and `k` for hole `k - 1`, whose arc length runs along that hole's own direction of travel from its own start — a sleeve sewn into an armhole cut as a hole. The loops come back last in `Garment.seam()`. An unknown pattern, or a loop past the pattern's holes, raises `BuildError`.

```python
garment.seam(seam: int) -> GarmentSeam
```
Seam `seam` read back, as a `GarmentSeam`.

```python
garment.remove_seam(seam: int) -> None
```
Removes seam `seam`.

```python
garment.seams() -> list[int]
```
The live seam ids, ascending.

```python
garment.validate(accuracy: float = 0.01) -> list[Issue]
```
Checks the garment, measuring outlines to `accuracy` (a fraction in (0, 1), 0.01 by default), and returns the issues found as `Issue` values, an empty list for a garment that is clean. Any edit afterwards clears them.

```python
garment.issue(index: int) -> Issue
```
Issue `index` of the last `Garment.validate()`, as an `Issue`. Before a validation, or past the last issue, raises `BuildError`.

```python
garment.cut_line(pattern: int, tolerance: float = 0.1) -> list[tuple[float, float]]
```
Pattern `pattern`'s cut line (the outline offset by its allowance) flattened to `tolerance` (0.1 by default), as (x, y) points.

```python
garment.range_points(pattern: int, start: float, end: float, tolerance: float = 0.1) -> list[tuple[float, float]]
```
The points of pattern `pattern`'s outline between arc lengths `start` and `end`, flattened to `tolerance` (0.1 by default), as (x, y) points.

```python
garment.to_aama(tolerance: float = 0.1, author: 'str | None' = None) -> str
```
The patterns as AAMA DXF text, curves flattened to `tolerance` (0.1 by default), with `author` in the header when given. The text is written as metric, so a garment from a non-millimetre document must be converted to millimetres first.

```python
garment.set_piece_sim(pattern: int, *, frozen=None, strengthen=None, pressure=None) -> None
```
Sets pattern `pattern`'s piece settings; those not given keep their value. `frozen`: the piece holds still in the cloth and the others still collide with it; `strengthen`: multiplies its stretch and bending stiffness, at least 1; `pressure`: Pa on its front side (the frame's +z), negative pulls inward. `(False, 1, 0)` is unset. A value out of its range or an unknown pattern raises `BuildError`.

```python
garment.piece_sim(pattern: int) -> PieceSim
```
Pattern `pattern`'s settings as a `PieceSim`, the defaults when unset.

```python
garment.set_shrinkage(fabric: int, warp: float = 1.0, weft: float = 1.0) -> None
```
Sets fabric `fabric`'s shrinkage: the rest length ratios along the warp and the weft, each in [0.5, 2] (0.95 shrinks by 5 %); `(1, 1)` clears it.

```python
garment.shrinkage(fabric: int) -> tuple[float, float]
```
Fabric `fabric`'s `(warp, weft)` shrinkage, `(1, 1)` when unset.

```python
garment.set_fold(pattern: int, index: int, angle: 'float | None', strength: float = 1.0) -> None
```
Folds pattern `pattern`'s internal line `index`, which must be a `FOLD` line, to `angle` radians in [0, 2 pi] (pi is flat; CLO's 0 to 360 degrees, 180 flat, in radians), with `strength` (at least 0, 1 by default) multiplying the hinge bending along it. `None` for `angle` clears the fold.

```python
garment.fold(pattern: int, index: int) -> Fold | None
```
The `Fold` set on pattern `pattern`'s internal line `index`, or `None`.

```python
garment.add_tack(a: int, a_at: 'tuple[float, float]', b: int, b_at: 'tuple[float, float]') -> int
```
A tack joining the point `a_at` (u, v in pattern space) of pattern `a` to `b_at` of pattern `b` (the same pattern joins two points of one piece): the cloth sews and welds it as a seam pair, counted apart (`Cloth.tack_pairs()`). Its id, never reused.

```python
garment.remove_tack(tack: int) -> None
```
Removes tack `tack`. An unknown id raises `BuildError`.

```python
garment.tacks() -> list[GarmentTack]
```
Every tack as a `GarmentTack`, by ascending id.

```python
garment.add_elastic_internal(pattern: int, index: int, ratio: float, stiffness: float) -> int
```
An elastic along pattern `pattern`'s internal line `index`: its rest length is `ratio` (in (0, 1]; 0.7 gathers the line to 70 %) of the line's, pulled with `stiffness` (above 0, g mm/s^2). Its id, never reused.

```python
garment.add_elastic_outline(pattern: int, start: float, end: float, ratio: float, stiffness: float) -> int
```
As `Garment.add_elastic_internal()`, along pattern `pattern`'s outline between arc lengths `start` and `end`.

```python
garment.remove_elastic(elastic: int) -> None
```
Removes elastic `elastic`. An unknown id raises `BuildError`.

```python
garment.elastics() -> list[GarmentElastic]
```
Every elastic as a `GarmentElastic`, by ascending id.

```python
garment.set_seam_strength(seam: int, strength: float) -> None
```
Sets seam `seam`'s strength, which multiplies its cross-seam hinges: at least 1; 1 clears it.

```python
garment.seam_strength(seam: int) -> float
```
Seam `seam`'s strength, 1 when unset.

```python
garment.set_pins(pins: 'Iterable[tuple[int, float, float]]') -> None
```
Replaces the saved pins: `(pattern, u, v)` points in pattern space that a new `Cloth` holds still. An empty list clears them.

```python
garment.pins() -> list[tuple[int, float, float]]
```
The saved pins as `(pattern, u, v)`, in the order set.

```python
garment.set_sim_options(options: 'dict[str, object] | None' = None) -> None
```
Saves the options a `Cloth` built from this garment without `options` starts from, by `Cloth.OPTION_FIELDS` name (`gravity` as one `(x, y, z)` too): what is given replaces the saved set, the rest stay the cloth's defaults. Nothing given clears them. A value the cloth would refuse raises `BuildError`.

```python
garment.sim_options() -> dict[str, float]
```
The saved cloth options, by `Cloth.OPTION_FIELDS` name: only those set.

```python
garment.close_dart_cut(pattern: int, internal: int, accuracy: float = 1e-06) -> int
```
Closes pattern `pattern`'s dart, internal line `internal`, by cutting it out: the outline between `a` and `b` becomes the two legs, the dart mark is removed (later internal lines move down one), seams, notches and elastics re-anchor by arc length, and a seam sewing the legs together (reversed, apex to apex) is added. That seam's id. `accuracy` (relative, 1e-6 by default) measures the outline and is the slack for `a` and `b` on it. A line that is not a dart, a seam across the dart's opening, a line partly in the cut-away wedge or an outline that would cross itself raises `BuildError`.

```python
garment.close_dart_folded(pattern: int, internal: int, accuracy: float = 1e-06) -> int
```
Closes pattern `pattern`'s dart `internal` by folding it under; the outline stays. The mark becomes the leg from the apex to `a` (a `LINE`); the leg to `b` (a `LINE`) and the centre line (a `FOLD` set to 2 pi radians) are appended; tacks pair the legs at equal distances from the apex, one per particle spacing, then `a` with `b`. The number of tacks made (the newest ids, the `a`-`b` tack last).

```python
garment.rotate_dart(pattern: int, internal: int, to: float, accuracy: float = 1e-06) -> None
```
Moves pattern `pattern`'s dart `internal` to the outline arc length `to`, pivoting on its apex: the outline between the dart and `to` rotates about the apex by the dart's angle, closing the old dart and opening a new one at `to` with the same index, apex and angle. Notches, internal lines and pins on the rotated stretch move with it. A `to` on the dart or on a seam, a pleat on the stretch or an outline that would cross itself raises `BuildError`.

```python
garment.add_pleats(pattern: int, line: 'tuple[tuple[float, float], tuple[float, float]]', across: 'tuple[tuple[float, float], tuple[float, float]]', count: int, depth: float, *, kind=0, direction=1, top_tack=True, accuracy=1e-06) -> int
```
Pleats pattern `pattern`: `line` (two points) is the first pleat's first mark, usually waist to hem; `across` (two points) gives the direction the pleats repeat in and, by its extent across `line`, the width they finish at. `count` pleats `depth` deep: `kind` `Garment.KNIFE` (two folds, takes in twice the depth) or `Garment.BOX` (four); `direction` `Garment.LEFT` or `Garment.RIGHT` (the way a knife pleat's folded edge faces); `top_tack` (on by default) tacks each outer fold to its placement line at `line`'s start edge. The fold lines (outer 2 pi radians, inner 0, pre-folded) are appended to the pattern's internal lines and kept as a pleat group: its id. An invalid spec, a mark off the piece or along its edge, folds crossing existing ones or another group's stretch raises `BuildError`.

```python
garment.remove_pleats(group: int) -> None
```
Removes pleat group `group`: exactly its fold lines (later internal lines move down, and the folds, elastics and other groups naming them follow), its tacks and the group. An unknown group raises `BuildError`.

```python
garment.pleats() -> list[PleatGroup]
```
Every pleat group as a `PleatGroup`, by ascending id.

```python
garment.set_fold_prefold(pattern: int, index: int, on: bool = True) -> None
```
Starts the fold on pattern `pattern`'s internal line `index` already folded (`on`, the default) or flat: the cloth folds the piece's start positions along it before arranging (straight, parallel lines only). Pleats are made with it on. The line must have a fold set (`Garment.set_fold()`, which keeps this).

```python
garment.fold_prefold(pattern: int, index: int) -> bool
```
Whether the fold on pattern `pattern`'s internal line `index` starts pre-folded (`False` when none is set).

```python
garment.add_topstitch(pattern: int, start: 'float | None' = None, end: 'float | None' = None, *, loop=0, index=None, offset=0.0, stitch_length=3.0, thread=0.4, rows=1, gap=0.0, colour=(0.1, 0.1, 0.1), accuracy=1e-06) -> int
```
Topstitch on pattern `pattern`, drawn only (no change to the drape): along its outline loop `loop` (0, the outer loop, by default; `k` for hole `k - 1`) between the arc lengths `start` and `end`, the first row `offset` in from the edge; or, with `index`, along its internal line `index` (no offset; a second row runs `gap` to the line's left). One stitch every `stitch_length` (3 by default, at least `thread`, the thread's diameter, 0.4 by default), `rows` 1 or 2, the second `gap` further in, in `colour` (r, g, b in 0..1). A row stops short of a corner its path runs into. Its id, never reused. `accuracy` (relative, 1e-6 by default) measures the outline. A bad value, an unknown pattern or line, or rows that collapse or leave the piece raises `BuildError` (`trim refused (OffsetTooLarge): ...`; in C, `cadaclysm_blacksmith_garment_add_topstitch_outline` and `_internal`).

```python
garment.add_button(pattern: int, at: 'tuple[float, float]', diameter: float = 15.0, *, thickness=3.0, holes=4, colour=(0.9, 0.9, 0.85), mass=None, accuracy=1e-06) -> int
```
A rigid button centred at `at` on pattern `pattern`, at least its radius in from the edge: `diameter` (15 by default), `thickness`, `holes` 0, 2 or 4, `colour`, and `mass` in g (by default a plastic button's, 0.6 g at 15 mm, scaling with area), which weighs the cloth under it. Its id. A centre off the piece or too near its edge raises `BuildError`.

```python
garment.add_buttonhole(pattern: int, at: 'tuple[float, float]', length: float, *, angle=0.0, colour=(0.1, 0.1, 0.1), accuracy=1e-06) -> int
```
A buttonhole (a stitched bar ring) centred at `at` on pattern `pattern`, `length` long along `angle` (radians from the pattern's +x toward +y, 0 by default); both ends on the piece. Its id.

```python
garment.fasten(button: int, hole: int, accuracy: float = 1e-06) -> int
```
Fastens button `button` through buttonhole `hole`, which must be at least the button's diameter plus 2 mm long: a tack joins their centres (`Garment.tacks()`), which the cloth sews closed. The fastening's id. A button or buttonhole already fastened raises `BuildError`.

```python
garment.add_zipper(seam: int, *, tape_width=12.0, tooth_pitch=5.0, tooth_mass=0.05, stiffness=2.0, colour=(0.1, 0.1, 0.1), accuracy=1e-06) -> int
```
A closed zipper along seam `seam`: tape `tape_width` wide each side (12 by default), teeth alternating sides every `tooth_pitch` (5), each `tooth_mass` g (0.05, a metal tooth's estimate), and `stiffness` (2, at least 1) multiplying the seam's strength in the cloth. One zipper per seam. Its id.

```python
garment.remove_trim(trim: int) -> None
```
Removes trim `trim`: a fastening takes its tack with it; a button or buttonhole its fastening and that tack. Removing a pattern, a seam or an internal line takes the trims on it. An unknown id raises `BuildError`.

```python
garment.move_trim(trim: int, at: 'tuple[float, float]', accuracy: float = 1e-06) -> None
```
Moves button or buttonhole `trim`'s centre to `at`; its fastening's tack end follows. A point off the piece raises `BuildError`.

```python
garment.trims() -> list
```
Every trim, by ascending id, as a `TrimTopstitch`, `TrimButton`, `TrimButtonhole`, `TrimFastening` or `TrimZipper`. In C, `cadaclysm_blacksmith_garment_trims` lends them as records of 15 doubles, `{id, kind, ...}`, NaN past each kind's own fields (the header lists the layouts).

```python
garment.trim_instances(accuracy: float = 1e-06) -> list[TrimInstance]
```
Every trim that fits laid out as `TrimInstance` values: rigid copies of small template meshes set on the pieces in pattern space — a stitch every stitch length along a topstitch, one button or buttonhole bar, a zipper's slider, teeth and tape strips — in trim id order and along each trim's path. The kernel says which template (`Garment.TEMPLATE_STITCH`, `BUTTON`, `BUTTONHOLE_BAR`, `TOOTH`, `TAPE` or `SLIDER`) at which size; the caller makes the meshes. A trim that no longer fits its garment (after a point edit, say) is left out: `Garment.trim_skipped()`.

```python
garment.trim_skipped(accuracy: float = 1e-06) -> list[tuple[int, int]]
```
The trims `Garment.trim_instances()` leaves out, as `(trim, issue)`: `Garment.BAD_TRIM` (22), or `Garment.UNMEASURABLE` for every trim when `accuracy` is not in (0, 1). `Garment.validate()` reports the same records as `BAD_TRIM` issues.

```python
garment.trim_fits(trim: int, accuracy: float = 1e-06) -> bool
```
Whether trim `trim` still lays out — what `Garment.trim_instances()` checks per trim, after a point edit, say: `False` for an unknown id or an `accuracy` not in (0, 1).

### PieceSim

```python
class PieceSim(NamedTuple)
```

A pattern's simulation settings, as `Garment.piece_sim()` returns them, a named tuple: `frozen` (the piece holds still), `strengthen` (at least 1) and `pressure` (Pa on its front side).

### Fold

```python
class Fold(NamedTuple)
```

A fold on a fold line, as `Garment.fold()` returns it, a named tuple: the `angle` in radians (pi is flat) and the `strength` of its hinges.

### GarmentTack

```python
class GarmentTack(NamedTuple)
```

A tack read back by `Garment.tacks()`, as a named tuple: its `id`, and the point `a_at` (u, v) of pattern `a` joined to the point `b_at` of pattern `b`.

### GarmentElastic

```python
class GarmentElastic(NamedTuple)
```

An elastic read back by `Garment.elastics()`, as a named tuple: its `id` and `pattern`; on an internal line its `index` is set and `start` and `end` are `None`, on the outline the other way round (the arc-length range); its rest length is `ratio` of the line's, pulled with `stiffness`.

### PleatGroup

```python
class PleatGroup(NamedTuple)
```

A pleat group read back by `Garment.pleats()`, as a named tuple: its `id` and `pattern`; the spec `Garment.add_pleats()` took (`line` and `across` as two `(x, y)` points each, `count`, `depth`, `kind`, `direction`, `top_tack`); `internal`, the fold lines it made by internal line index (pleat by pleat, in order across); and `tacks`, its top tacks' ids.

### TrimTopstitch

```python
class TrimTopstitch(NamedTuple)
```

A topstitch read back by `Garment.trims()`, as a named tuple: its `id` and `pattern`; on the outline `start`, `end` (arc lengths) and `loop`, with `index` `None`, or on an internal line its `index`, with the other three `None`; then `offset`, `stitch_length`, `thread`, `rows`, `gap` and `colour`.

### TrimButton

```python
class TrimButton(NamedTuple)
```

A button read back by `Garment.trims()`, as a named tuple: `id`, `pattern`, its centre `at`, `diameter`, `thickness`, `holes`, `colour` and `mass` (g).

### TrimButtonhole

```python
class TrimButtonhole(NamedTuple)
```

A buttonhole read back by `Garment.trims()`, as a named tuple: `id`, `pattern`, its centre `at`, `angle`, `length` and `colour`.

### TrimFastening

```python
class TrimFastening(NamedTuple)
```

A fastening read back by `Garment.trims()`, as a named tuple: its `id`, the `button` and `hole` trims it joins, and the `tack` that holds them.

### TrimZipper

```python
class TrimZipper(NamedTuple)
```

A zipper read back by `Garment.trims()`, as a named tuple: `id`, `seam`, `tape_width`, `tooth_pitch`, `tooth_mass`, `stiffness` and `colour`.

### TrimInstance

```python
class TrimInstance(NamedTuple)
```

One trim laid out by `Garment.trim_instances()`, as a named tuple: the `trim` it belongs to, the `pattern` and the pattern-space point `at` it sits on, the `angle` its template's +x takes, the `offset` along the cloth's normal (positive on the front), the `template` (`Garment.TEMPLATE_*`) and its `size` key (a stitch: length, thread, 0; a button: diameter, thickness, holes; a buttonhole bar: length, bar width, bar thickness; a tooth: pitch, depth, thickness; tape: width, length, thickness; a slider: tape width, pitch, 0), the `colour` and the `mass` (g). `placed(template)` turns it into a `TrimPlacement` for `Cloth.set_trims()`.

```python
trimInstance.placed(template: int) -> TrimPlacement
```
This instance as a `TrimPlacement` drawn with template index `template`.

### TrimPlacement

```python
class TrimPlacement(NamedTuple)
```

One rigid trim copy for `Cloth.set_trims()`, as a named tuple: `trim`, `pattern`, `at`, `angle`, `offset`, `template` (an index into the templates given with it) and `mass`. In C, eight doubles in that order (`CADACLYSM_BLACKSMITH_CLOTH_TRIM_PLACEMENT`).

### Issue

```python
class Issue(NamedTuple)
```

One thing `Garment.validate()` found, as a named tuple. `severity` is `Garment.ERROR` or `Garment.WARNING`; `kind` what was found (`Garment.SEAM_OVERLAP`, `Garment.SEAM_LENGTH_MISMATCH`, ...); `ratio` the length ratio of a seam length mismatch, `None` for every other kind; `message` the issue in words, naming the parts.

### GarmentSeam

```python
class GarmentSeam(NamedTuple)
```

A seam read back by `Garment.seam()`, as a named tuple: pattern `a`'s arc-length range `a_from` to `a_to` sewn to pattern `b`'s `b_from` to `b_to`, `reversed` when one range runs against the other, then `a_loop` and `b_loop`, the loop each range is on: 0 for the outer loop, `k` for hole `k - 1` (`Garment.add_seam_loops()`).

### Cloth

```python
class Cloth
```

A cloth: a `Garment` simulated on an avatar. The garment's patterns are meshed and arranged round the avatar; each `step` then sews and drapes at once: the seam pairs pull together and weld while gravity pulls the cloth down. Gravity acts from the first frame, so a garment is usually sewn with it off and draped after: create the cloth with `gravity=(0, 0, 0)` (in C, the options `gravity.x`, `gravity.y` and `gravity.z`, indices 4 to 6, at 0), step about 60 frames until `status().welded_pairs` reaches `status().seam_pairs`, then `set_options` back to the defaults and step on to drape. Each seam pair closes at most at `sewing_speed`; a pair that stops closing short of the weld distance (where three or four pieces meet, the welded neighbours' tension can hold it there) gets a pull that grows over a few frames until it welds. Units are grams, millimetres and seconds, as the garment's.

`avatar` is `None` (no body: the cloth only falls), the bytes of a binary or ASCII STL file, or `(positions, indices)`: xyz triples and index triples. `options` overrides `Cloth.default_options()` by the kernel's own names; without it the cloth starts from the garment's saved options (`Garment.set_sim_options()`) over the defaults. The garment's piece settings, folds, tacks, elastics, seam strengths and saved pins are read as it is meshed. The cloth does not keep the garment: a later edit to it changes nothing until `Cloth.remesh_pattern()`. Close it when done, or let the language's scope do it; see Lifetimes.

The options are twenty numbers, in the order of `Cloth.OPTION_FIELDS`: `particle_distance`, `frame_dt`, `substeps`, `iterations`, `gravity.x`, `gravity.y`, `gravity.z`, `damping`, `local_damping`, `air_drag`, `air_lift`, `air_density`, `sewing_stiffness`, `sewing_speed`, `weld_distance`, `avatar_thickness`, `self_thickness`, `self_stiffness`, `self_collision` and `drag_stiffness`. The gravity components are the dotted names `gravity.x`, `gravity.y` and `gravity.z`; `options` and `set_options` also take all three as one `gravity=(x, y, z)`, as in `set_options(gravity=(0, 0, 0))` (not both spellings at once). `particle_distance` is the default mesh spacing in mm and is fixed once the cloth exists; a `garment.pattern` node's own `particle_distance` meshes that piece finer or coarser, and a seam between two spacings is sampled at the finer one on both sides. `self_thickness` is the *minimum* contact thickness of the cloth against itself: a fabric thicker than it separates at its own thickness, a thinner one at this, and it must stay below `weld_distance` so that seams still close. A seam pair whose two points come within `weld_distance` merges them into one; where three or more pieces meet, a pair sharing a point with one that merges, or with one merged already, merges within twice it, so the corner closes whole.

A blown-up simulation does not raise: read `Cloth.status()`. `non_finite` counts the particles whose position or velocity is not finite, `dropped` the self-collision elements that were too large or not finite to be hashed, and `max_speed` is the farthest a particle moved over the last frame, divided by the frame's time, in mm/s; a healthy cloth has `non_finite` and `dropped` at zero.

The lists the library lends (positions, triangles, links) are borrowed from the cloth in the C ABI and stay valid only until the next call on the same cloth; this wrapper copies them before a call returns, so they survive `step` and `Cloth.remesh_pattern()`, which can change the vertex and triangle counts: read the lists again afterwards. A refused call raises the kernel's error with the call's name first (`cloth_pin: vertex 9999 is not a sim vertex (2731 vertices)`).

On the GPU: in the browser, a WebGPU `View` steps a cloth on the graphics card and writes its vertices straight into what it draws — `showCloth(cloth)` shows and uploads it, `stepCloth(id, frames)` steps it, `clothPositions(id)` and `clothHealth(id)` read it back (promises), and `pinCloth`, `unpinCloth`, `dragCloth`, `freezeCloth` and `setClothOptions` edit it; `clothGpu` is false on WebGL2, where the cloth stays on the CPU. Not in this wrapper yet: the GPU cloth is the web View's only, the View's C ABI and the other wrappers come later. By default the GPU also runs the intersection analysis that untangles a cloth caught through itself, as the CPU does; `showCloth(cloth, {gia: false})` turns it off on the GPU, a little faster (a T-shirt drapes at about 31 fps against 30). `showCloth(cloth, {colours})` paints each sim vertex its own colour (one RGB in 0..1 per vertex, in the cloth's vertex order — a garment's pieces in their fabrics' colours), kept as the GPU moves the vertices. `setClothMap(id, {map, min, max})` draws a fit map on the GPU cloth as it moves (`map` one of `'strain'`, `'weft'`, `'warp'`, `'bias'` or `'stress'`, coloured over `min..max` on `Cloth.strain_colours()`' ramp), and `setClothMap(id, null)` puts the colours it was shown with back; for a cloth stepped on the CPU, `showMesh({positions, normals, indices, colours})` takes one RGB in 0..1 per vertex. Not in this wrapper yet either: both are the web View's only, the View's C ABI and the other wrappers come later.

Fabric materials: `showCloth(cloth, {uvs, decalUvs, material})` draws the cloth with textures and a fabric's lighting (Lambert, GGX and a cloth sheen), `uvs` two numbers per sim vertex and `material` `{textures: [{image, wrap}], groups, sets: [{base, normal, roughness, decal, roughnessFactor, normalStrength, sheen, sheenRoughness}]}` — PNG, JPEG, WebP or KTX2 images, and per sim vertex its set in `groups` (a garment's pieces in their fabrics); a thick cloth's back faces draw no print. `setClothMaterial(id, material)` replaces it (`null` takes it off), and a fit map shows the cloth without it until `setClothMap(id, null)`. For a cloth stepped on the CPU, `showMesh({positions, normals, indices, uvs, decalUvs, material})` and `setMeshMaterial(id, material)` take the same. Not in this wrapper yet: these are the web View's only, the View's C ABI and the other wrappers come later.

Fit maps and tape measures: `Cloth.strain()` reads a fit map per sim vertex — `Cloth.STRAIN` (the largest of weft, warp and both bias strains), `WEFT`, `WARP`, `BIAS` or `STRESS` (in C, the codes `CADACLYSM_BLACKSMITH_STRAIN_MAP_*`, 1 to 5) — and `Cloth.strain_colours()` colours it on a blue-to-red ramp for `showCloth` or `showMesh`. `Cloth.tape_path()` and `Cloth.tape_girth()` measure any triangle mesh — the avatar's or the cloth's own — along its surface; neither needs a cloth.

Trims: `Cloth.set_trims()` sets a garment's buttons, stitching and zippers on the cloth as rigid template meshes — the placements from `Garment.trim_instances()`, the meshes built by the caller (a button a cylinder with its holes cut, meshed with `Solid.mesh`) — once, before the first step. Their mass weighs the particles under them; a fastening's tack and a zipper's seam strength reach the cloth through the garment. `Cloth.trim_vertices()` places every template vertex on the cloth as it is now, to draw after each `step`.

```python
Cloth.OPTION_FIELDS = ('particle_distance', 'frame_dt', 'substeps', 'iterations', 'gravity.x', 'gravity.y', 'gravity.z', 'damping', 'local_damping', 'air_drag', 'air_lift', 'air_density', 'sewing_stiffness', 'sewing_speed', 'weld_distance', 'avatar_thickness', 'self_thickness', 'self_stiffness', 'self_collision', 'drag_stiffness')
```
The names of the twenty options, in order: `particle_distance`, `frame_dt`, `substeps`, `iterations`, `gravity.x`, `gravity.y`, `gravity.z`, `damping`, `local_damping`, `air_drag`, `air_lift`, `air_density`, `sewing_stiffness`, `sewing_speed`, `weld_distance`, `avatar_thickness`, `self_thickness`, `self_stiffness`, `self_collision` and `drag_stiffness`.

```python
Cloth.STATUS_FIELDS = ClothStatus._fields
```
The names of `ClothStatus`'s eight fields, in order: `frame`, `vertices`, `triangles`, `seam_pairs`, `welded_pairs`, `non_finite`, `dropped` and `max_speed`.

```python
cloth.close() -> None
```
Free this handle now. Leaving a `with` block or the garbage collector does the same.

```python
Cloth.default_options() -> dict[str, float]
```
The options a new cloth starts with, as a dict keyed by `OPTION_FIELDS` name: `particle_distance`, `frame_dt`, `substeps`, `iterations`, `gravity.x`, `gravity.y`, `gravity.z`, `damping`, `local_damping`, `air_drag`, `air_lift`, `air_density`, `sewing_stiffness`, `sewing_speed`, `weld_distance`, `avatar_thickness`, `self_thickness`, `self_stiffness`, `self_collision` and `drag_stiffness`.

```python
cloth.options() -> dict[str, float]
```
The cloth's current options, keyed as `Cloth.default_options()`.

```python
cloth.set_options() -> None
```
Merges `changes` (by option name, or `gravity` as one `(x, y, z)`, as in `set_options(gravity=(0, 0, 0))`) into the current options. `particle_distance` cannot change, and a refused set (an unknown name, a `self_thickness` or fabric thickness that is not below `weld_distance`) raises `BuildError` and leaves the options as they were.

```python
cloth.step(frames: int = 1) -> None
```
Advances the simulation by `frames` frames (1 by default), each `frame_dt` seconds, sewing and draping together under the current options (sew with gravity off first: see `Cloth`). Check `Cloth.status()` afterwards for a blow-up.

```python
cloth.status() -> ClothStatus
```
The simulation's state, as a `ClothStatus`.

```python
cloth.positions() -> list[tuple[float, float, float]]
```
The current position of every sim vertex, in mm, as (x, y, z) triples. A copy.

```python
cloth.rest() -> list[tuple[float, float, float]]
```
Each sim vertex's arranged starting position in 3D, in mm, as (x, y, z) triples. A copy.

```python
cloth.triangles() -> list[tuple[int, int, int]]
```
The sim mesh's triangles, as triples of vertex indices into `Cloth.positions()`.

```python
cloth.vertex_patterns() -> list[int]
```
The id of the garment pattern each sim vertex belongs to. Every sim vertex keeps its own pattern: a weld across a seam merges the two vertices' particles, not the vertices.

```python
cloth.vertex_links() -> list[tuple[float, float]]
```
Each sim vertex's exact absolute (u, v) on its pattern, in mm, as pairs.

```python
cloth.vertex_link(v: int) -> tuple[int, float, float]
```
Vertex `v`'s `(pattern, u, v)`: its pattern id and its exact (u, v) on it, in mm. A vertex past the last raises `BuildError`.

```python
cloth.pin(v: int, at: 'Iterable[float] | None' = None) -> None
```
Pins vertex `v` at `at` (x, y, z in mm), or where it is now when `None`. A pinned vertex does not move until `Cloth.unpin()`. An unknown vertex raises `BuildError`.

```python
cloth.unpin(v: int) -> None
```
Releases vertex `v`'s pin. An unknown vertex raises `BuildError`.

```python
cloth.drag(v: int, target: 'Iterable[float] | None' = None) -> None
```
Pulls vertex `v` towards `target` (x, y, z in mm) with the `drag_stiffness` spring; `None` releases the drag. An unknown vertex raises `BuildError`.

```python
cloth.remesh_pattern(garment: 'Garment', pattern: int) -> None
```
Meshes pattern `pattern` of `garment` again after its outline changed there, keeping the rest of the cloth where it is. The vertex and triangle counts may change: read the lists again. An unknown pattern raises `BuildError`.

```python
cloth.freeze(pattern: int, on: bool = True) -> None
```
Freezes pattern `pattern` (`on`, the default) or unfreezes it: a frozen piece's particles hold still and the other pieces still collide with it; unfrozen, they move again (except the pinned ones). A pattern the cloth does not have raises `BuildError`.

```python
cloth.is_frozen(pattern: int) -> bool
```
Whether pattern `pattern` is frozen.

```python
cloth.tack_pairs() -> int
```
The tack pairs in the sim mesh (a tack whose two ends meet at one vertex has none).

```python
cloth.welded_tacks() -> int
```
The tack pairs welded into one particle: tacking is done when this reaches `Cloth.tack_pairs()`.

```python
cloth.set_trims(placements: 'Iterable[TrimPlacement]', templates: 'Iterable[tuple]') -> None
```
Sets the trims, once, before the first step: `placements` are `TrimPlacement` values (`TrimInstance`'s `placed(template)` makes one) and `templates` `(positions, normals, indices)` meshes in their own frame — mm, +x along the placement's angle, +z out of the cloth's front, one normal per position, three indices per triangle, as `Solid.mesh` gives them. Each placement is located on its pattern's mesh and its mass added to the particles under it. A placement more than the particle distance off its piece, a template index past the templates, a bad template, a second call or a call after the first step raises `BuildError`, naming the placement; the cloth then keeps no trims.

```python
cloth.trim_vertex_count() -> int
```
The trim vertices: placement by placement, each template's vertices in its order (0 without trims).

```python
cloth.trim_vertices() -> tuple[list[tuple[float, float, float]], list[tuple[float, float, float]]]
```
Every trim vertex placed on the cloth as it is now, as `(positions, normals)`: (x, y, z) triples in mm, rigid in each placement's frame on its triangle. In C, one borrowed `float` list, the positions then the normals. A copy.

```python
cloth.trim_indices() -> list[tuple[int, int, int]]
```
The trims' triangles, triples of indices into `Cloth.trim_vertices()`.

```python
cloth.remesh_pattern_trims(garment: 'Garment', pattern: int, placements: 'Iterable[TrimPlacement]', templates: 'Iterable[tuple]') -> None
```
`Cloth.remesh_pattern()` that also replaces every trim with `placements` and `templates`, as for `Cloth.set_trims()` — pass the edited garment's `Garment.trim_instances()` — so the drawing and the mass follow outline edits and moved, added or removed trims. Valid at any frame. A placement more than the particle distance off its piece is dropped with every placement of its trim and named by `Cloth.skipped_trims()`; a bad placement or template, or an unknown pattern, raises `BuildError`, changing nothing.

```python
cloth.skipped_trims() -> list[tuple[int, str]]
```
The trims the latest re-mesh dropped because they no longer fit their piece, as `(trim, reason)`, once each: empty after `Cloth.set_trims()` and after a re-mesh that dropped none. In C, `cadaclysm_blacksmith_cloth_skipped_trims` lends the trim ids and `cadaclysm_blacksmith_cloth_skipped_trim_reason` gives each reason.

```python
cloth.strain(map: int = 1, positions: 'Iterable[Iterable[float]] | None' = None) -> list[float]
```
Fit map `map` per sim vertex (`Cloth.STRAIN` by default, `WEFT`, `WARP`, `BIAS` or `STRESS`): the rest-area weighted mean over the vertex's triangles, NaN for a vertex none of whose triangles has a value. Strains are fractions (0.05 is 5 %); stress is membrane force per width in g/s² (mN/m: divide by 1000 for N/m). `positions`, one (x, y, z) per sim vertex, are read as floats in place of the cloth's own — those from `Cloth.positions()`, or a web View's `clothPositions`, give the values the GPU colours. An unknown map or a position count that is not one per sim vertex raises `BuildError`.

```python
cloth.strain_colours(map: int, lo: float, hi: float, positions: 'Iterable[Iterable[float]] | None' = None) -> list[tuple[float, float, float]]
```
Fit map `map` as one (r, g, b) in 0..1 per sim vertex, each channel a byte over 255: blue at `lo`, through cyan, green and yellow, to red at `hi`, clamped outside, grey for a vertex with no value — the colours `showCloth` and `showMesh` take. `positions` as `Cloth.strain()`. `lo` not below `hi`, or a range that is not finite, raises `BuildError`.

```python
Cloth.tape_path(positions: 'Iterable[Iterable[float]]', indices: 'Iterable[Iterable[int]]', points: 'Iterable[Iterable[float]]', closed: bool = False) -> list[tuple[float, float, float]]
```
A tape measure laid on the triangle mesh `(positions, indices)` — xyz triples and index triples — through `points`, each snapped to the mesh: between two points the tape follows the mesh's section by the plane through both that holds the mean of their face normals. Vertices at exactly equal positions are welded, so the faces of an avatar and a cloth's seams join; an open edge stops the tape. With `closed` it also runs from the last point back to the first, which is not repeated. Returns the path's points; its length is the polyline's. Fewer than two points, or no surface path between two of them (`no surface path from point 0 to 1`), raises `BuildError`.

```python
Cloth.tape_girth(positions: 'Iterable[Iterable[float]]', indices: 'Iterable[Iterable[int]]', point: 'Iterable[float]', normal: 'Iterable[float]', hull: bool = False) -> list[tuple[float, float, float]]
```
The girth of the triangle mesh `(positions, indices)` (as `Cloth.tape_path()`'s) in the plane through `point` with `normal`: the closed section loop through the triangle nearest `point`, or with `hull` its convex hull in the plane — what a real tape round a body reads. Returns the loop's points, the first not repeated. A zero normal, a plane that misses the mesh, or a loop that leaves through an open edge (`the section through the point is not closed`) raises `BuildError`.

### ClothStatus

```python
class ClothStatus(NamedTuple)
```

The state of a simulation, as `Cloth.status()` returns it, a named tuple: the `frame` count, the sim `vertices` and `triangles`, the `seam_pairs` in the sim mesh and the `welded_pairs` closed so far (sewing is done when `welded_pairs == seam_pairs`), then the health: `non_finite` live particles (a position or velocity that is not finite), `dropped` (the most hash elements one self-collision gather dropped during the last `step`, which only a blown-up state produces) and `max_speed`, the farthest a particle moved over the last frame divided by the frame's time, in mm/s (0 before the first frame). The counts are converted exactly; a cloth is healthy when `non_finite` and `dropped` are both zero.

### BuildError

```python
class BuildError(Exception)
```

What the kernel refused, in its own words: a profile that crosses itself, a fillet too large for its faces, a boolean with nothing left. Raised by the call that failed, at once.

```python
buildError.ids  (attribute)
```
The ids a `Sketch` refusal names, as a list: the constraints a new constraint, value or reference conflicts with (`Sketch.coincident()` and the other constraint methods, `Sketch.set_value()`, `Sketch.set_driving()`, `Sketch.update_reference()`), or the entities still using a point (`Sketch.remove_entity()`). Empty when the refusal names none, and for every error outside a sketch — so a sketcher's interface can mark the clash without reading the text.
