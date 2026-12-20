-- Generated from crates/cadaclysm-blacksmith-capi/include/cadaclysm_blacksmith.h by gen_cdef.py. Do not edit; rerun the script.
return [[
static const uint32_t CADACLYSM_BLACKSMITH_NONE = 0xffffffff;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_TRANSLATE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_ROTATE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_SCALE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_VISIBLE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_COLOUR = 4;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_GHOST = 5;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_VALUE = 6;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_EYE = 7;

static const uint32_t CADACLYSM_BLACKSMITH_CHANNEL_LOOK = 8;

static const uint32_t CADACLYSM_BLACKSMITH_EXPLODE_TRANSLATE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_EXPLODE_ROTATE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_EXPLODE_RADIAL = 2;

static const uint32_t CADACLYSM_BLACKSMITH_HOLE_THROUGH = 0;

static const uint32_t CADACLYSM_BLACKSMITH_HOLE_BLIND = 1;

static const uint32_t CADACLYSM_BLACKSMITH_HOLE_TO_FACE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_HOLE_TO_NEXT = 3;

static const uint32_t CADACLYSM_BLACKSMITH_HOLE_SIMPLE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_HOLE_COUNTERBORE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_HOLE_COUNTERSINK = 2;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_CUT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_JOIN = 1;

static const uint32_t CADACLYSM_BLACKSMITH_RIB_BOTH = 0;

static const uint32_t CADACLYSM_BLACKSMITH_RIB_FRONT = 1;

static const uint32_t CADACLYSM_BLACKSMITH_RIB_BACK = 2;

static const uint32_t CADACLYSM_BLACKSMITH_WEB_BOTH = 0;

static const uint32_t CADACLYSM_BLACKSMITH_WEB_LEFT = 1;

static const uint32_t CADACLYSM_BLACKSMITH_WEB_RIGHT = 2;

static const uint32_t CADACLYSM_BLACKSMITH_ORIENT_FIXED = 0;

static const uint32_t CADACLYSM_BLACKSMITH_ORIENT_PATH = 1;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_ISO_METRIC_COARSE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_ISO_METRIC_FINE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_UNC = 2;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_UNF = 3;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_NPT = 4;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_BSPT = 5;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_STARTS_SHIFT = 8;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_LEFT_HANDED = 1;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_REVERSE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_THREAD_COSMETIC = 4;

static const uint32_t CADACLYSM_BLACKSMITH_DOME_SPHERICAL = 0;

static const uint32_t CADACLYSM_BLACKSMITH_DOME_ELLIPTICAL = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SLOT_RECTANGULAR = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SLOT_BALL_END = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SLOT_U = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SLOT_T = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SLOT_DOVETAIL = 4;

static const uint32_t CADACLYSM_BLACKSMITH_FILL_SQUARE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_FILL_HEXAGONAL = 1;

static const uint32_t CADACLYSM_BLACKSMITH_FILL_CIRCULAR = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SERIES_MISSED = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SERIES_START = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SERIES_MIDDLE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SERIES_END = 3;

static const uint32_t CADACLYSM_BLACKSMITH_WRAP_LENGTH_TRUE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_WRAP_PROJECTED = 1;

static const uint32_t CADACLYSM_BLACKSMITH_ELEMENT_BORE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_ELEMENT_COUNTERSINK = 1;

static const uint32_t CADACLYSM_BLACKSMITH_ELEMENT_TAPER = 2;

static const uint32_t CADACLYSM_BLACKSMITH_ELEMENT_TAPPED = 3;

static const uint32_t CADACLYSM_BLACKSMITH_FROM_MESH_REPORT_LEN = 14;

static const uint32_t CADACLYSM_BLACKSMITH_FROM_MESH_MODE_FACETED = 0;

static const uint32_t CADACLYSM_BLACKSMITH_FROM_MESH_MODE_PLANES = 1;

static const uint32_t CADACLYSM_BLACKSMITH_FROM_MESH_MODE_PRISMATIC = 2;

static const uint32_t CADACLYSM_BLACKSMITH_GEAR_TIP_ROUND = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GEAR_TIP_OGIVE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_OUTSIDE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_INSIDE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_ON = 2;

static const uint32_t CADACLYSM_BLACKSMITH_DRAFT_POSITIVE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_DRAFT_NEGATIVE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_DRAFT_VERTICAL = 2;

static const uint32_t CADACLYSM_BLACKSMITH_DRAFT_MIXED = 3;

static const uint32_t CADACLYSM_BLACKSMITH_DRAFT_UNDERCUT = 4;

static const uint32_t CADACLYSM_BLACKSMITH_CLOTH_OPTIONS = 20;

static const uint32_t CADACLYSM_BLACKSMITH_CLOTH_STATUS = 8;

static const uint32_t CADACLYSM_BLACKSMITH_STRAIN_MAP_STRAIN = 1;

static const uint32_t CADACLYSM_BLACKSMITH_STRAIN_MAP_WEFT = 2;

static const uint32_t CADACLYSM_BLACKSMITH_STRAIN_MAP_WARP = 3;

static const uint32_t CADACLYSM_BLACKSMITH_STRAIN_MAP_BIAS = 4;

static const uint32_t CADACLYSM_BLACKSMITH_STRAIN_MAP_STRESS = 5;

static const uint32_t CADACLYSM_BLACKSMITH_CLOTH_TRIM_PLACEMENT = 8;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_NOTCH_SLIT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_NOTCH_V = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_NOTCH_T = 2;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_NOTCH_CASTLE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_NOTCH_U = 4;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_INTERNAL_LINE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_INTERNAL_FOLD = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_INTERNAL_DART = 2;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_SEVERITY_ERROR = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_SEVERITY_WARNING = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_UNKNOWN_FABRIC = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_UNKNOWN_PATTERN = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_ALLOWANCE_COUNT = 2;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_ZERO_GRAIN = 3;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_NEGATIVE_FABRIC_VALUE = 4;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_NEGATIVE_ALLOWANCE = 5;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_NOTCH_OUT_OF_RANGE = 6;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_RANGE_OUT_OF_RANGE = 7;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_EMPTY_RANGE = 8;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_SEAM_OVERLAP = 9;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_SEAM_LENGTH_MISMATCH = 10;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_UNMEASURABLE = 11;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_FOLD_NOT_ON_FOLD_LINE = 12;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_SIM_VALUE_OUT_OF_RANGE = 13;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_POINT_OUTSIDE_PIECE = 14;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_UNKNOWN_ELASTIC_LINE = 15;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_UNKNOWN_SEAM = 16;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ELASTIC_INTERNAL = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ELASTIC_OUTLINE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_NOT_A_DART = 17;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_DART_REFUSED = 18;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_PLEAT_REFUSED = 19;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_BAD_PLEAT_GROUP = 20;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_TRIM_REFUSED = 21;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_ISSUE_BAD_TRIM = 22;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_PLEAT_KNIFE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_PLEAT_BOX = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_PLEAT_LEFT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_PLEAT_RIGHT = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_FABRIC_PARAMS = 20;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TRIM_TOPSTITCH = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TRIM_BUTTON = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TRIM_BUTTONHOLE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TRIM_FASTENING = 3;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TRIM_ZIPPER = 4;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_STITCH_OUTLINE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_STITCH_INTERNAL = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TEMPLATE_STITCH = 0;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TEMPLATE_BUTTON = 1;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TEMPLATE_BUTTONHOLE_BAR = 2;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TEMPLATE_TOOTH = 3;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TEMPLATE_TAPE = 4;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TEMPLATE_SLIDER = 5;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TRIM_RECORD = 15;

static const uint32_t CADACLYSM_BLACKSMITH_GARMENT_TRIM_INSTANCE = 14;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_PARALLEL = 0;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_PERSPECTIVE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_SHARP = 0;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_SMOOTH = 1;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_OUTLINE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_ISO = 3;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_BOUNDARY = 4;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_SOURCE_EDGE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_SOURCE_FACE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_HLR_SOURCE_MESH_EDGE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_INTERPOLATE_NEAREST = 0;

static const uint32_t CADACLYSM_BLACKSMITH_INTERPOLATE_LINEAR = 1;

static const uint32_t CADACLYSM_BLACKSMITH_INTERPOLATE_COSINE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_INTERPOLATE_CUBIC = 3;

static const uint32_t CADACLYSM_BLACKSMITH_INTERPOLATE_CATMULL_ROM = 4;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_SPEC_LEN = 26;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_NEW_BODY = 0;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_JOIN_BODY = 1;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_CUT_BODY = 2;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_INTERSECT_BODY = 3;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_START_PROFILE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_START_OFFSET = 1;

static const uint32_t CADACLYSM_BLACKSMITH_FEATURE_START_FACE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_NONE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_DISTANCE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_THROUGH_ALL = 2;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_TO_NEXT = 3;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_TO_FACE = 4;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_TO_BODY = 5;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_TO_POINT = 6;

static const uint32_t CADACLYSM_BLACKSMITH_BOUND_TO_PLANE = 7;

static const uint32_t CADACLYSM_BLACKSMITH_CONIC_NONE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_CONIC_CIRCLE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_CONIC_ELLIPSE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_CONIC_HYPERBOLA = 3;

static const uint32_t CADACLYSM_BLACKSMITH_CONIC_PARABOLA = 4;

static const uint32_t CADACLYSM_BLACKSMITH_EQUATION_SURFACE_REPORT_LEN = 7;

static const uint32_t CADACLYSM_BLACKSMITH_IMPLICIT_REPORT_LEN = 5;

static const uint32_t CADACLYSM_BLACKSMITH_LATTICE_GYROID = 0;

static const uint32_t CADACLYSM_BLACKSMITH_LATTICE_SCHWARZ_P = 1;

static const uint32_t CADACLYSM_BLACKSMITH_LATTICE_DIAMOND = 2;

static const uint32_t CADACLYSM_BLACKSMITH_PROJECT_NORMAL = 0;

static const uint32_t CADACLYSM_BLACKSMITH_PROJECT_ALONG = 1;

static const uint32_t CADACLYSM_BLACKSMITH_PROJECT_FROM_EYE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_TRANSPARENT = 0xffffffff;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_EDGES = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_CURVES = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_ISOCURVES = 4;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_POLYLINES = 8;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_SILHOUETTES = 16;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_HIDDEN_REMOVED = 32;

static const uint32_t CADACLYSM_BLACKSMITH_SVG_HIDDEN_DASHED = 64;

static const uint32_t CADACLYSM_BLACKSMITH_COIL_CIRCLE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_COIL_SQUARE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_COIL_TRIANGLE_OUT = 2;

static const uint32_t CADACLYSM_BLACKSMITH_COIL_TRIANGLE_IN = 3;

static const uint32_t CADACLYSM_BLACKSMITH_COIL_INSIDE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_COIL_ON = 1;

static const uint32_t CADACLYSM_BLACKSMITH_COIL_OUTSIDE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_CONTAINS_OUTSIDE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_CONTAINS_INSIDE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_CONTAINS_ON = 2;

static const uint32_t CADACLYSM_BLACKSMITH_RELATION_DISJOINT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_RELATION_TOUCHING = 1;

static const uint32_t CADACLYSM_BLACKSMITH_RELATION_OVERLAPPING = 2;

static const uint32_t CADACLYSM_BLACKSMITH_RELATION_A_INSIDE_B = 3;

static const uint32_t CADACLYSM_BLACKSMITH_RELATION_B_INSIDE_A = 4;

static const uint32_t CADACLYSM_BLACKSMITH_RELATION_EQUAL = 5;

static const uint32_t CADACLYSM_BLACKSMITH_OFFSET_ROUND = 0;

static const uint32_t CADACLYSM_BLACKSMITH_OFFSET_SHARP = 1;

static const uint32_t CADACLYSM_BLACKSMITH_OFFSET_SMOOTH = 2;

static const uint32_t CADACLYSM_BLACKSMITH_OFFSET_CHAMFER = 3;

static const uint32_t CADACLYSM_BLACKSMITH_OFFSET_END_NONE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_OFFSET_END_FLAT = 1;

static const uint32_t CADACLYSM_BLACKSMITH_OFFSET_END_ROUND = 2;

static const uint32_t CADACLYSM_BLACKSMITH_RESTRICT_REPORT = 5;

static const uint32_t CADACLYSM_BLACKSMITH_RELIEF_NONE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_RELIEF_RECTANGULAR = 1;

static const uint32_t CADACLYSM_BLACKSMITH_RELIEF_ROUND = 2;

static const uint32_t CADACLYSM_BLACKSMITH_RELIEF_TEAR = 3;

static const uint32_t CADACLYSM_BLACKSMITH_CORNER_NONE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_CORNER_SQUARE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_CORNER_ROUND = 2;

static const uint32_t CADACLYSM_BLACKSMITH_CORNER_TEAR = 3;

static const uint32_t CADACLYSM_BLACKSMITH_HEM_FLAT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_HEM_OPEN = 1;

static const uint32_t CADACLYSM_BLACKSMITH_HEM_ROLLED = 2;

static const uint32_t CADACLYSM_BLACKSMITH_HEM_TEARDROP = 3;

static const uint32_t CADACLYSM_BLACKSMITH_HEM_ROPE = 4;

static const uint32_t CADACLYSM_BLACKSMITH_HEM_DOUBLE = 5;

static const uint32_t CADACLYSM_BLACKSMITH_FLAT_EXTENTS = 1;

static const uint32_t CADACLYSM_BLACKSMITH_FLAT_TABLE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_FLAT_LABELS = 4;

static const uint32_t CADACLYSM_BLACKSMITH_FLAT_NOTES = 8;

static const uint32_t CADACLYSM_BLACKSMITH_FLAT_DIMENSIONS = 16;

static const uint32_t CADACLYSM_BLACKSMITH_FLAT_FOLDED = 32;

static const uint32_t CADACLYSM_BLACKSMITH_JOG_FACES = 0;

static const uint32_t CADACLYSM_BLACKSMITH_JOG_INSIDE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_JOG_OVERALL = 2;

static const uint32_t CADACLYSM_BLACKSMITH_CLOSURE_BUTT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_CLOSURE_OVERLAP = 1;

static const uint32_t CADACLYSM_BLACKSMITH_CLOSURE_UNDERLAP = 2;

static const uint32_t CADACLYSM_BLACKSMITH_BREAK_NONE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_BREAK_FILLET = 1;

static const uint32_t CADACLYSM_BLACKSMITH_BREAK_CHAMFER = 2;

static const uint32_t CADACLYSM_BLACKSMITH_FORM_LOUVRE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_FORM_DIMPLE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_FORM_EMBOSS = 2;

static const uint32_t CADACLYSM_BLACKSMITH_FORM_LANCE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_FORM_RIB = 4;

static const uint32_t CADACLYSM_BLACKSMITH_FORM_GUSSET = 5;

static const uint32_t CADACLYSM_BLACKSMITH_FORM_PUNCH = 6;

static const uint32_t CADACLYSM_BLACKSMITH_BEND_ALLOWANCE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_BEND_DEDUCTION = 1;

static const uint32_t CADACLYSM_BLACKSMITH_BEND_K_FACTOR = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_POINT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_LINE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_CIRCLE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_ARC = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_FREE_CURVE = 4;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_ELLIPSE = 5;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_ELLIPTICAL_ARC = 6;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_FITTED_SPLINE = 7;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_TEXT = 8;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_EQUATION_CURVE = 9;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_PARABOLA = 10;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_SURFACE = 11;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_TEXT_BOX = 12;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_TEXT_PATH = 13;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ENTITY_IMAGE = 14;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_NO_ENTITY = 0xffffffff;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_COINCIDENT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_ON_LINE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_ON_CIRCLE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_HORIZONTAL = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_VERTICAL = 4;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PARALLEL = 5;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PERPENDICULAR = 6;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_COLLINEAR = 7;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TANGENT = 8;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TANGENT_AT_END = 9;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CONCENTRIC = 10;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_EQUAL_LENGTH = 11;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_EQUAL_RADIUS = 12;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_MIDPOINT = 13;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_SYMMETRIC = 14;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_FIX = 15;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_DISTANCE = 16;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_LINE_DISTANCE = 17;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_LINE_DISTANCE = 18;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CIRCLE_LINE_DISTANCE = 19;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CIRCLE_DISTANCE = 20;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_HORIZONTAL_DISTANCE = 21;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_VERTICAL_DISTANCE = 22;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_LENGTH = 23;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_ANGLE = 24;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_RADIUS = 25;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_DIAMETER = 26;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_SMOOTH = 27;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TRANSLATED = 28;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_ROTATED = 29;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CONCENTRIC_DISTANCE = 30;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_MAJOR_RADIUS = 31;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_MINOR_RADIUS = 32;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_ON_SURFACE = 33;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PARALLEL_TO_SURFACE = 34;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PERPENDICULAR_TO_SURFACE = 35;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_SURFACE_DISTANCE = 36;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CENTRELINE_DISTANCE = 37;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_RHO = 38;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TANGENT_DISTANCE = 39;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PLACED = 40;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ALIGN_LEFT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ALIGN_CENTRE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ALIGN_RIGHT = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ALIGN_TOP = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ALIGN_MIDDLE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_ALIGN_BOTTOM = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_SENSE_AUTO = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_SENSE_POSITIVE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_SENSE_NEGATIVE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_END_START = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_END_END = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_STATUS_CONVERGED = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_STATUS_CONFLICTING = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_STATUS_DIVERGED = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_STATE_UNDER = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_STATE_FULL = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_STATE_OVER = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_DOF_REDUNDANT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_DOF_CONFLICTING = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_DOF_FREE_ENTITIES = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_PART_CONSTRAINTS = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_PART_REDUNDANT = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_PART_CONFLICTING = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_PART_FREE_ENTITIES = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_FEATURE_CIRCULAR = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_FEATURE_RECTANGULAR = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SKETCH_FEATURE_POLYGON = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SQUISH_FREE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SQUISH_STRETCH_MOSTLY = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SQUISH_STRETCH_ONLY = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SQUISH_COMPRESS_MOSTLY = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SQUISH_COMPRESS_ONLY = 4;

static const uint32_t CADACLYSM_BLACKSMITH_UNTRIM_HOLES = 0;

static const uint32_t CADACLYSM_BLACKSMITH_UNTRIM_OUTER = 1;

static const uint32_t CADACLYSM_BLACKSMITH_UNTRIM_ALL = 2;

static const uint32_t CADACLYSM_BLACKSMITH_DIVIDE_CLOSED = 0;

static const uint32_t CADACLYSM_BLACKSMITH_DIVIDE_ANGLE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_DIVIDE_AREA = 2;

static const uint32_t CADACLYSM_BLACKSMITH_DIVIDE_CONTINUITY = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SMALL_SOLIDS_REMOVE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SMALL_SOLIDS_MERGE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SMALL_SOLIDS_MERGE_ELSE_REMOVE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_RULING_TANGENT = 0;

static const uint32_t CADACLYSM_BLACKSMITH_RULING_NORMAL = 1;

static const uint32_t CADACLYSM_BLACKSMITH_RULING_DIRECTION = 2;

static const uint32_t CADACLYSM_BLACKSMITH_NURBS_PROCEDURAL = 0;

static const uint32_t CADACLYSM_BLACKSMITH_NURBS_ANALYTIC = 1;

static const uint32_t CADACLYSM_BLACKSMITH_NURBS_ALL = 2;

static const uint32_t CADACLYSM_BLACKSMITH_EDGE_RULE_ALL = 0;

static const uint32_t CADACLYSM_BLACKSMITH_EDGE_RULE_CONCAVE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_EDGE_RULE_CONVEX = 2;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_LINE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_CIRCLE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_ARC = 2;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_ELLIPSE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_SPHERE = 4;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_CYLINDER = 5;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_CONE = 6;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_TORUS = 7;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_CUBOID = 8;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_RECTANGLE = 9;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_TRIANGLE = 10;

static const uint32_t CADACLYSM_BLACKSMITH_VALUE_RAY = 11;

static const uint32_t CADACLYSM_BLACKSMITH_SECTION_SQUARE_TUBE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SECTION_RECT_TUBE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SECTION_ROUND_TUBE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SECTION_ANGLE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SECTION_CHANNEL = 4;

static const uint32_t CADACLYSM_BLACKSMITH_SECTION_I_BEAM = 5;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_ORIGIN = 0;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_CENTRE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_BOTTOM_LEFT = 2;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_BOTTOM = 3;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_BOTTOM_RIGHT = 4;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_LEFT = 5;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_RIGHT = 6;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_TOP_LEFT = 7;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_TOP = 8;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_TOP_RIGHT = 9;

static const uint32_t CADACLYSM_BLACKSMITH_ANCHOR_CENTROID = 10;

static const uint32_t CADACLYSM_BLACKSMITH_FRAME_MITER = 0;

static const uint32_t CADACLYSM_BLACKSMITH_FRAME_BUTT = 1;

static const uint32_t CADACLYSM_BLACKSMITH_FRAME_SQUARE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_JOINT_MITER = 0;

static const uint32_t CADACLYSM_BLACKSMITH_JOINT_BUTT = 1;

static const uint32_t CADACLYSM_BLACKSMITH_JOINT_TRIM_TO_MEMBER = 2;

static const uint32_t CADACLYSM_BLACKSMITH_JOINT_SQUARE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_PLANE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_CYLINDER = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_CONE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_SPHERE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_TORUS = 4;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_NURBS = 5;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_REVOLUTION = 6;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_EXTRUSION = 7;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_OTHER = 8;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_HIT_LINE = 0;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_HIT_CIRCLE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_HIT_ELLIPSE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_HIT_POINT = 3;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_HIT_COINCIDENT = 4;

static const uint32_t CADACLYSM_BLACKSMITH_SURFACE_HIT_CURVE = 5;

static const uint32_t CADACLYSM_BLACKSMITH_ENTITY_BODY = 0;

static const uint32_t CADACLYSM_BLACKSMITH_ENTITY_FACE = 1;

static const uint32_t CADACLYSM_BLACKSMITH_ENTITY_EDGE = 2;

static const uint32_t CADACLYSM_BLACKSMITH_ENTITY_VERTEX = 3;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_OPEN = 0;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_MITER = 1;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_BUTT = 2;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_SQUARE = 3;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_END_CAP = 4;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_START = 0;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_END = 1;

static const uint32_t CADACLYSM_BLACKSMITH_STRUCTURE_THROUGH = 2;

static const uint32_t CADACLYSM_BLACKSMITH_EVOLVED_SHARP = 0;

static const uint32_t CADACLYSM_BLACKSMITH_EVOLVED_ROUND = 1;

typedef enum CadaclysmBlacksmithPmiKind {

  CADACLYSM_BLACKSMITH_PMI_DATUM = 0,

  CADACLYSM_BLACKSMITH_PMI_DATUM_TARGET = 1,

  CADACLYSM_BLACKSMITH_PMI_DIMENSION = 2,

  CADACLYSM_BLACKSMITH_PMI_TOLERANCE = 3,

  CADACLYSM_BLACKSMITH_PMI_NOTE = 4,

  CADACLYSM_BLACKSMITH_PMI_SURFACE_FINISH = 5,

  CADACLYSM_BLACKSMITH_PMI_GRAPHICAL = 6,
} CadaclysmBlacksmithPmiKind;

typedef enum CadaclysmBlacksmithPmiElement {

  CADACLYSM_BLACKSMITH_PMI_ELEMENT_FACE = 0,

  CADACLYSM_BLACKSMITH_PMI_ELEMENT_EDGE = 1,

  CADACLYSM_BLACKSMITH_PMI_ELEMENT_BODY = 2,
} CadaclysmBlacksmithPmiElement;

typedef struct CadaclysmBlacksmithAnimation CadaclysmBlacksmithAnimation;

typedef struct CadaclysmBlacksmithAssembly CadaclysmBlacksmithAssembly;

typedef struct CadaclysmBlacksmithCancel CadaclysmBlacksmithCancel;

typedef struct CadaclysmBlacksmithCheck CadaclysmBlacksmithCheck;

typedef struct CadaclysmBlacksmithClashes CadaclysmBlacksmithClashes;

typedef struct CadaclysmBlacksmithClassifier CadaclysmBlacksmithClassifier;

typedef struct CadaclysmBlacksmithCloth CadaclysmBlacksmithCloth;

typedef struct CadaclysmBlacksmithCollider CadaclysmBlacksmithCollider;

typedef struct CadaclysmBlacksmithCollisions CadaclysmBlacksmithCollisions;

typedef struct CadaclysmBlacksmithCompositeCurve CadaclysmBlacksmithCompositeCurve;

typedef struct CadaclysmBlacksmithCurveList CadaclysmBlacksmithCurveList;

typedef struct CadaclysmBlacksmithCutList CadaclysmBlacksmithCutList;

typedef struct CadaclysmBlacksmithCuttingTable CadaclysmBlacksmithCuttingTable;

typedef struct CadaclysmBlacksmithDiagnostics CadaclysmBlacksmithDiagnostics;

typedef struct CadaclysmBlacksmithDocument CadaclysmBlacksmithDocument;

typedef struct CadaclysmBlacksmithDraftAnalysis CadaclysmBlacksmithDraftAnalysis;

typedef struct CadaclysmBlacksmithDrawingFile CadaclysmBlacksmithDrawingFile;

typedef struct CadaclysmBlacksmithExpression CadaclysmBlacksmithExpression;

typedef struct CadaclysmBlacksmithFemMesh CadaclysmBlacksmithFemMesh;

typedef struct CadaclysmBlacksmithFlatPattern CadaclysmBlacksmithFlatPattern;

typedef struct CadaclysmBlacksmithGarment CadaclysmBlacksmithGarment;

typedef struct CadaclysmBlacksmithHatch CadaclysmBlacksmithHatch;

typedef struct CadaclysmBlacksmithHeal CadaclysmBlacksmithHeal;

typedef struct CadaclysmBlacksmithHealth CadaclysmBlacksmithHealth;

typedef struct CadaclysmBlacksmithHistory CadaclysmBlacksmithHistory;

typedef struct CadaclysmBlacksmithHits CadaclysmBlacksmithHits;

typedef struct CadaclysmBlacksmithHlr CadaclysmBlacksmithHlr;

typedef struct CadaclysmBlacksmithInterpolator CadaclysmBlacksmithInterpolator;

typedef struct CadaclysmBlacksmithIntersection CadaclysmBlacksmithIntersection;

typedef struct CadaclysmBlacksmithJob CadaclysmBlacksmithJob;

typedef struct CadaclysmBlacksmithJointCandidates CadaclysmBlacksmithJointCandidates;

typedef struct CadaclysmBlacksmithMachiningTime CadaclysmBlacksmithMachiningTime;

typedef struct CadaclysmBlacksmithMedialAxis CadaclysmBlacksmithMedialAxis;

typedef struct CadaclysmBlacksmithMeshThicknesses CadaclysmBlacksmithMeshThicknesses;

typedef struct CadaclysmBlacksmithMorph CadaclysmBlacksmithMorph;

typedef struct CadaclysmBlacksmithNest CadaclysmBlacksmithNest;

typedef struct CadaclysmBlacksmithNurbsCurve CadaclysmBlacksmithNurbsCurve;

typedef struct CadaclysmBlacksmithNurbsSurface CadaclysmBlacksmithNurbsSurface;

typedef struct CadaclysmBlacksmithOperations CadaclysmBlacksmithOperations;

typedef struct CadaclysmBlacksmithPage CadaclysmBlacksmithPage;

typedef struct CadaclysmBlacksmithPartEvaluation CadaclysmBlacksmithPartEvaluation;

typedef struct CadaclysmBlacksmithPath CadaclysmBlacksmithPath;

typedef struct CadaclysmBlacksmithPolygonSet CadaclysmBlacksmithPolygonSet;

typedef struct CadaclysmBlacksmithPolygonSetLines CadaclysmBlacksmithPolygonSetLines;

typedef struct CadaclysmBlacksmithProfile CadaclysmBlacksmithProfile;

typedef struct CadaclysmBlacksmithProfileList CadaclysmBlacksmithProfileList;

typedef struct CadaclysmBlacksmithPrograms CadaclysmBlacksmithPrograms;

typedef struct CadaclysmBlacksmithProjector CadaclysmBlacksmithProjector;

typedef struct CadaclysmBlacksmithRTree CadaclysmBlacksmithRTree;

typedef struct CadaclysmBlacksmithRTreeHits CadaclysmBlacksmithRTreeHits;

typedef struct CadaclysmBlacksmithRTreePairs CadaclysmBlacksmithRTreePairs;

typedef struct CadaclysmBlacksmithRecognize CadaclysmBlacksmithRecognize;

typedef struct CadaclysmBlacksmithRegions CadaclysmBlacksmithRegions;

typedef struct CadaclysmBlacksmithReport CadaclysmBlacksmithReport;

typedef struct CadaclysmBlacksmithSamples CadaclysmBlacksmithSamples;

typedef struct CadaclysmBlacksmithSketch CadaclysmBlacksmithSketch;

typedef struct CadaclysmBlacksmithSolid CadaclysmBlacksmithSolid;

typedef struct CadaclysmBlacksmithSquished CadaclysmBlacksmithSquished;

typedef struct CadaclysmBlacksmithStock CadaclysmBlacksmithStock;

typedef struct CadaclysmBlacksmithStructure CadaclysmBlacksmithStructure;

typedef struct CadaclysmBlacksmithSubd CadaclysmBlacksmithSubd;

typedef struct CadaclysmBlacksmithSweepPath CadaclysmBlacksmithSweepPath;

typedef struct CadaclysmBlacksmithSweptClashes CadaclysmBlacksmithSweptClashes;

typedef struct CadaclysmBlacksmithTessellation CadaclysmBlacksmithTessellation;

typedef struct CadaclysmBlacksmithThicknessGauge CadaclysmBlacksmithThicknessGauge;

typedef struct CadaclysmBlacksmithThicknesses CadaclysmBlacksmithThicknesses;

typedef struct CadaclysmBlacksmithTool CadaclysmBlacksmithTool;

typedef struct CadaclysmBlacksmithTriangleMesh CadaclysmBlacksmithTriangleMesh;

typedef struct CadaclysmBlacksmithUnrolled CadaclysmBlacksmithUnrolled;

typedef struct CadaclysmBlacksmithWeldment CadaclysmBlacksmithWeldment;

typedef struct CadaclysmBlacksmithAt {
  double point[3];
  double tangent[3];
  double parameter;
  uint32_t segment;
  double error;
  int32_t from_polyline;
} CadaclysmBlacksmithAt;

typedef struct CadaclysmBlacksmithClash {
  uint32_t a;
  uint32_t b;
  const char *kind;
  double distance;
  double on_a[3];
  double on_b[3];
  const char *kind_a;
  uint32_t index_a;
  uint32_t edge_a;
  const char *kind_b;
  uint32_t index_b;
  uint32_t edge_b;
  int32_t refined;
  double depth;
  const char *text;
} CadaclysmBlacksmithClash;

typedef struct CadaclysmBlacksmithGearReport {
  double pitch_radius;
  double base_radius;
  double tip_radius;
  double root_radius;
  double thickness;
  bool undercut;
} CadaclysmBlacksmithGearReport;

typedef struct CadaclysmBlacksmithSettle {
  double value;
  bool contact;
  bool recoiled;
  double point_x;
  double point_y;
  double normal_x;
  double normal_y;
  uint32_t driver_loop;
  uint32_t driver_segment;
  uint32_t follower_loop;
  uint32_t follower_segment;
  uint32_t steps;
} CadaclysmBlacksmithSettle;

typedef struct CadaclysmBlacksmithSweptClash {
  uint32_t a;
  uint32_t b;
  double first_time;
  uint32_t interval_count;
} CadaclysmBlacksmithSweptClash;

typedef struct CadaclysmBlacksmithBox {
  double lo[3];
  double hi[3];
} CadaclysmBlacksmithBox;

typedef struct CadaclysmBlacksmithColliderStats {
  uint32_t considered;
  uint32_t world_boxes;
  uint32_t oriented_boxes;
  uint32_t skipped_share;
  uint32_t cached;
  uint32_t closed_form;
  uint32_t meshed;
  uint32_t refused;
  uint32_t confirmed;
} CadaclysmBlacksmithColliderStats;

typedef struct CadaclysmBlacksmithCollisionHit {
  uint32_t a;
  uint32_t b;
  bool overlap;
  double depth;
  const double *positions;
  const double *normals;
  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
  const char *text;
} CadaclysmBlacksmithCollisionHit;

typedef void (*CadaclysmBlacksmithDocumentProgress)(const char *node,
                                                    const char *phase,
                                                    size_t done,
                                                    size_t total,
                                                    void *user);

typedef void (*CadaclysmBlacksmithProgress)(const char *phase, size_t done, size_t total, void *user);

typedef struct CadaclysmBlacksmithDraftPoint {
  double point[3];
  double uv[2];
  double normal[3];
  double angle;
} CadaclysmBlacksmithDraftPoint;

typedef struct CadaclysmBlacksmithFaceDraft {
  uint32_t face;
  double min;
  double max;
  double area;
  double positive;
  double negative;
  double vertical;
  double undercut;
  uint32_t kind;
} CadaclysmBlacksmithFaceDraft;

typedef struct CadaclysmBlacksmithFemOptions {

  size_t size;

  double tolerance;

  double max_size;
} CadaclysmBlacksmithFemOptions;

typedef struct CadaclysmBlacksmithFemMeshView {

  const double *nodes;
  uint32_t node_count;

  const uint32_t *triangles;
  uint32_t triangle_count;

  const uint32_t *triangle_face;

  const uint32_t *node_kind;

  const uint32_t *node_entity;

  uint32_t face_count;

  uint32_t edge_count;

  uint32_t vertex_count;

  uint32_t open_edge_count;

  uint32_t folded_edge_count;

  bool watertight;

  bool from_mesh;

  double min_angle;

  uint32_t worst_triangle;

  double longest_edge;
} CadaclysmBlacksmithFemMeshView;

typedef struct CadaclysmBlacksmithFemEdge {

  uint32_t id;

  const uint32_t *nodes;
  uint32_t node_count;

  const uint32_t *runs;
  uint32_t run_count;

  uint32_t face_a;

  uint32_t face_b;

  uint32_t end_a;

  uint32_t end_b;

  bool closed;

  bool seam;
} CadaclysmBlacksmithFemEdge;

typedef struct CadaclysmBlacksmithFemVertex {

  uint32_t node;

  double point[3];

  bool has_position;
} CadaclysmBlacksmithFemVertex;

typedef struct CadaclysmBlacksmithPoint {
  double x;
  double y;
  double z;
} CadaclysmBlacksmithPoint;

typedef struct CadaclysmBlacksmithSpot {
  uint32_t loop_index;
  uint32_t segment;
  double t;
  uint32_t face;
  double u;
  double v;
} CadaclysmBlacksmithSpot;

typedef struct CadaclysmBlacksmithHit {
  bool run;
  bool touch;
  struct CadaclysmBlacksmithPoint start;
  struct CadaclysmBlacksmithPoint end;
  struct CadaclysmBlacksmithSpot a_start;
  struct CadaclysmBlacksmithSpot a_end;
  struct CadaclysmBlacksmithSpot b_start;
  struct CadaclysmBlacksmithSpot b_end;
} CadaclysmBlacksmithHit;

typedef struct CadaclysmBlacksmithHlrOptions {
  uint32_t size;

  uint32_t projection;

  double direction[3];

  double up[3];

  double eye[3];

  double target[3];

  double tolerance;

  double smooth_angle;

  double feature_angle;

  uint32_t iso;

  uint32_t reserved;
} CadaclysmBlacksmithHlrOptions;

typedef struct CadaclysmBlacksmithHlrLine {

  uint32_t kind;

  uint32_t visible;

  uint32_t solid;

  uint32_t source_kind;

  uint32_t source;

  uint32_t source2;

  uint32_t bezier_count;

  uint32_t reserved;

  double length2d;

  double length3d;
} CadaclysmBlacksmithHlrLine;

typedef struct CadaclysmBlacksmithHlrReport {

  uint32_t candidates;

  uint32_t segments;

  uint32_t crossings;

  uint32_t pieces;

  uint32_t degenerate;

  uint32_t rays;

  uint32_t mesh_hits;

  uint32_t rejected;

  uint32_t grazes;

  uint32_t unsettled;

  uint32_t mesh_only;

  uint32_t fallback_edges;

  uint32_t failed_solids;

  uint32_t reserved;

  double candidate_length;

  double degenerate_length;

  double tolerance;
} CadaclysmBlacksmithHlrReport;

typedef struct CadaclysmBlacksmithFinding {
  const char *kind;
  uint32_t argument;
  uint32_t index;
  uint32_t other;
  double size;
} CadaclysmBlacksmithFinding;

typedef struct CadaclysmBlacksmithChain {
  const double *points;
  uint32_t point_count;
  uint32_t face_a;
  uint32_t face_b;
  bool closed;
  bool tangent;
  bool has_curve;
} CadaclysmBlacksmithChain;

typedef struct CadaclysmBlacksmithCurve {

  const char *kind;
  struct CadaclysmBlacksmithPoint origin;
  struct CadaclysmBlacksmithPoint x;
  struct CadaclysmBlacksmithPoint y;
  struct CadaclysmBlacksmithPoint z;
  double radius;
  double radius2;
  double t0;
  double t1;
  uint32_t degree;

  const double *knots;
  uint32_t knot_count;

  const double *poles;
  uint32_t pole_count;

  const double *weights;
} CadaclysmBlacksmithCurve;

typedef struct CadaclysmBlacksmithOverlap {
  uint32_t face_a;
  uint32_t face_b;
  const double *points;
  const uint32_t *loop_offsets;
  uint32_t point_count;
  uint32_t loop_count;
} CadaclysmBlacksmithOverlap;

typedef struct CadaclysmBlacksmithJointCandidate {
  double frame[12];
  double score;
  int32_t face_a;
  int32_t face_b;
  int32_t edge_a;
  int32_t edge_b;
} CadaclysmBlacksmithJointCandidate;

typedef struct CadaclysmBlacksmithFacePoint {
  double point[3];
  double uv[2];
  double distance;
  uint32_t where;
} CadaclysmBlacksmithFacePoint;

typedef struct CadaclysmBlacksmithEdgePoint {
  double point[3];
  double t;
  double distance;
  bool on;
} CadaclysmBlacksmithEdgePoint;

typedef struct CadaclysmBlacksmithEdgeConvexity {
  uint32_t kind;
  double angle_min;
  double angle_max;
  double at_min[3];
  double at_max[3];
  uint32_t samples;
} CadaclysmBlacksmithEdgeConvexity;

typedef struct CadaclysmBlacksmithAngle {
  double angle;
  double at_a[3];
  double at_b[3];
  uint32_t kind;
} CadaclysmBlacksmithAngle;

typedef struct CadaclysmBlacksmithMinimumRadius {
  double radius;
  double curvature;
  double at[3];
  double uv[2];
  double direction[3];
  uint32_t samples;
} CadaclysmBlacksmithMinimumRadius;

typedef struct CadaclysmBlacksmithAreaProperties {
  double area;
  double area_error;
  double perimeter;
  double centroid[2];
  double centroid_error;
  double second_moments[3];
  double moments_error;
  double principal_moments[2];
  double principal_axes[4];
  bool accuracy_met;
} CadaclysmBlacksmithAreaProperties;

typedef struct CadaclysmBlacksmithFaceCurvature {
  double point[3];
  double uv[2];
  double normal[3];
  double max;
  double min;
  double max_direction[3];
  double min_direction[3];
  double gaussian;
  double mean;
} CadaclysmBlacksmithFaceCurvature;

typedef struct CadaclysmBlacksmithRange {
  double min;
  double max;
  double min_at[3];
  double max_at[3];
} CadaclysmBlacksmithRange;

typedef struct CadaclysmBlacksmithFaceCurvatureMap {
  uint32_t samples;
  struct CadaclysmBlacksmithRange gaussian;
  struct CadaclysmBlacksmithRange mean;
  struct CadaclysmBlacksmithRange max;
  struct CadaclysmBlacksmithRange min;
  double radius;
  double radius_at[3];
} CadaclysmBlacksmithFaceCurvatureMap;

typedef struct CadaclysmBlacksmithFaceSlope {
  uint32_t samples;
  struct CadaclysmBlacksmithRange angle;
} CadaclysmBlacksmithFaceSlope;

typedef struct CadaclysmBlacksmithDeviation {
  uint32_t count;
  uint32_t within;
  double max;
  double max_at[3];
  double mean;
  double rms;
  double low;
  double high;
  double angle;
  double angle_at[3];
} CadaclysmBlacksmithDeviation;

typedef struct CadaclysmBlacksmithEdgeTangentPlane {
  double point[3];
  double normal[3];
  double tangent[3];
  double inward[3];
} CadaclysmBlacksmithEdgeTangentPlane;

typedef struct CadaclysmBlacksmithMassProperties {
  int32_t closed;
  int32_t inverted;
  int32_t accuracy_met;
  int32_t from_mesh;
  double area;
  double area_error;
  double volume;
  double volume_error;
  double centroid[3];
  double centroid_error;
  double inertia[9];
  double inertia_error;
  double principal_moments[3];
  double principal_axes[9];
} CadaclysmBlacksmithMassProperties;

typedef struct CadaclysmBlacksmithFaceArea {
  double area;
  double area_error;
  int32_t accuracy_met;
  int32_t from_mesh;
} CadaclysmBlacksmithFaceArea;

typedef struct CadaclysmBlacksmithAreaMass {
  double area;
  double area_error;
  double centroid[3];
  double centroid_error;
  double inertia[9];
  double inertia_error;
  double principal_moments[3];
  double principal_axes[9];
  double radii[3];
  int32_t accuracy_met;
} CadaclysmBlacksmithAreaMass;

typedef struct CadaclysmBlacksmithLengthMass {
  double length;
  double length_error;
  double centroid[3];
  double centroid_error;
  double inertia[9];
  double inertia_error;
  double principal_moments[3];
  double principal_axes[9];
  double radii[3];
  int32_t accuracy_met;
  int32_t from_polyline;
} CadaclysmBlacksmithLengthMass;

typedef struct CadaclysmBlacksmithOrientedBox {
  double centre[3];
  double axes[9];
  double half[3];
} CadaclysmBlacksmithOrientedBox;

typedef struct CadaclysmBlacksmithLength {
  double length;
  double error;
  int32_t accuracy_met;
  int32_t from_polyline;
} CadaclysmBlacksmithLength;

typedef struct CadaclysmBlacksmithClosest {
  double distance;
  double on_a[3];
  double on_b[3];
  const char *kind_a;
  uint32_t index_a;
  uint32_t edge_a;
  const char *kind_b;
  uint32_t index_b;
  uint32_t edge_b;
  int32_t refined;
} CadaclysmBlacksmithClosest;

typedef struct CadaclysmBlacksmithPointFoot {
  double distance;
  double point[3];
  const char *kind;
  uint32_t index;
  uint32_t edge;
  double uv[2];
  double normal[3];
  int32_t refined;
} CadaclysmBlacksmithPointFoot;

typedef struct CadaclysmBlacksmithCurvePair {
  double distance;
  double t_a;
  double point_a[3];
  double t_b;
  double point_b[3];
} CadaclysmBlacksmithCurvePair;

typedef struct CadaclysmBlacksmithCurveBodyFoot {
  double distance;
  double t;
  double point_on_curve[3];
  struct CadaclysmBlacksmithPointFoot body;
  int32_t crossing;
} CadaclysmBlacksmithCurveBodyFoot;

typedef struct CadaclysmBlacksmithMeshPoint {
  double point[3];
  double distance;
  uint32_t triangle;
  uint32_t kind;
  double barycentric[3];
  uint32_t vertices[2];
} CadaclysmBlacksmithMeshPoint;

typedef struct CadaclysmBlacksmithCurveMeshFoot {
  double distance;
  double t;
  double point_on_curve[3];
  struct CadaclysmBlacksmithMeshPoint mesh;
  int32_t crossing;
} CadaclysmBlacksmithCurveMeshFoot;

typedef struct CadaclysmBlacksmithSurfacePoint {
  double point[3];
  double distance;
  double u;
  double v;
  double normal[3];
  int32_t boundary;
} CadaclysmBlacksmithSurfacePoint;

typedef struct CadaclysmBlacksmithCurveSurfaceFoot {
  double distance;
  double t;
  double point_on_curve[3];
  struct CadaclysmBlacksmithSurfacePoint surface;
  int32_t crossing;
} CadaclysmBlacksmithCurveSurfaceFoot;

typedef struct CadaclysmBlacksmithNearestObject {
  uint32_t which;
  int32_t answer_kind;
  double distance;
  double t;
  double point_on_curve[3];
  double point_on_item[3];
  struct CadaclysmBlacksmithCurveBodyFoot body;
  struct CadaclysmBlacksmithCurvePair pair;
  struct CadaclysmBlacksmithCurveMeshFoot mesh;
  struct CadaclysmBlacksmithCurveSurfaceFoot surface;
} CadaclysmBlacksmithNearestObject;

typedef struct CadaclysmBlacksmithSurfaceCurvature {
  double k1;
  double k2;
  double dir1[3];
  double dir2[3];
  double gaussian;
  double mean;
  double normal[3];
} CadaclysmBlacksmithSurfaceCurvature;

typedef struct CadaclysmBlacksmithCurvatureDerivative {
  double k1;
  double k2;
  double direction[3];
  double d_k1;
  double d_k2;
  double d_gaussian;
  double d_mean;
  double grad_k1[3];
  double grad_k2[3];
  double grad_gaussian[3];
  double grad_mean[3];
  int32_t umbilic;
} CadaclysmBlacksmithCurvatureDerivative;

typedef struct CadaclysmBlacksmithRegion {
  int32_t finite;
  double min[3];
  double max[3];
  uint32_t sides;
  uint32_t shells;
} CadaclysmBlacksmithRegion;

typedef struct CadaclysmBlacksmithFaceSide {
  uint32_t face;
  int32_t sense;
} CadaclysmBlacksmithFaceSide;

typedef struct CadaclysmBlacksmithCurvature {
  double kappa;
  double tangent[3];
  double normal[3];
  double binormal[3];
  double centre[3];
  int32_t has_centre;
} CadaclysmBlacksmithCurvature;

typedef struct CadaclysmBlacksmithKnotContinuity {
  double angle;
  double angle_parameter;
  double angle_at[3];
  double curvature;
  double curvature_parameter;
  double curvature_at[3];
} CadaclysmBlacksmithKnotContinuity;

typedef struct CadaclysmBlacksmithContinuity {
  double gap;
  double gap_at[3];
  double angle;
  double angle_at[3];
  double curvature;
  double curvature_at[3];
  uint32_t samples;
} CadaclysmBlacksmithContinuity;

typedef struct CadaclysmBlacksmithCurvatureTurns {
  uint32_t gaussian_positive;
  uint32_t gaussian_negative;
  uint32_t gaussian_turns;
  uint32_t mean_positive;
  uint32_t mean_negative;
  uint32_t mean_turns;
  uint32_t samples;
} CadaclysmBlacksmithCurvatureTurns;

typedef struct CadaclysmBlacksmithHighlightKink {
  double angle;
  double at[3];
  double light_point[3];
  double light_direction[3];
  uint32_t samples;
} CadaclysmBlacksmithHighlightKink;

typedef struct CadaclysmBlacksmithPatchBoundary {
  const struct CadaclysmBlacksmithSolid *sheet;
  uint32_t face;
  uint32_t side;
  double from;
  double to;
  uint32_t level;
  const struct CadaclysmBlacksmithNurbsCurve *curve;
} CadaclysmBlacksmithPatchBoundary;

typedef struct CadaclysmBlacksmithPatchReport {
  uint32_t faces;
  struct CadaclysmBlacksmithContinuity boundary;
  struct CadaclysmBlacksmithContinuity internal;
  double corner_angle;
} CadaclysmBlacksmithPatchReport;

typedef struct CadaclysmBlacksmithFaceMatch {
  const struct CadaclysmBlacksmithSolid *solid;
  uint32_t face;
  uint32_t level;
  double weight;
} CadaclysmBlacksmithFaceMatch;

typedef struct CadaclysmBlacksmithCurveInfo {
  uint32_t plane;
  int32_t closed;
  int32_t exact;
  double error;
} CadaclysmBlacksmithCurveInfo;

typedef struct CadaclysmBlacksmithJoinReport {
  uint32_t sewn;
  uint32_t naked_before;
  uint32_t naked_after;
  uint32_t refused;
  uint32_t turned;
  double worst_gap;
  int32_t closed;
} CadaclysmBlacksmithJoinReport;

typedef struct CadaclysmBlacksmithMesh {

  const float *positions;

  const float *normals;

  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmBlacksmithMesh;

typedef struct CadaclysmBlacksmithMesh64 {
  const double *positions;
  const double *normals;
  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmBlacksmithMesh64;

typedef struct CadaclysmBlacksmithFaceTriangles {

  const uint32_t *counts;
  uint32_t face_count;
} CadaclysmBlacksmithFaceTriangles;

typedef struct CadaclysmBlacksmithPolylines {
  const float *points;

  const uint32_t *offsets;
  uint32_t point_count;
  uint32_t polyline_count;
} CadaclysmBlacksmithPolylines;

typedef struct CadaclysmBlacksmithColours {
  const double *rgb;
  uint32_t count;
} CadaclysmBlacksmithColours;

typedef struct CadaclysmBlacksmithEdgeNormals {
  const float *normals;
  uint32_t count;
} CadaclysmBlacksmithEdgeNormals;

typedef struct CadaclysmBlacksmithSvgOptions {
  uint32_t size;

  uint32_t up;

  double azimuth;

  double elevation;

  double fov;

  double width;
  double height;

  double margin;

  double tolerance;

  double stroke_width;

  uint32_t stroke;

  uint32_t background;

  uint32_t flags;
} CadaclysmBlacksmithSvgOptions;

typedef struct CadaclysmBlacksmithGpuFace {
  uint32_t kind;
  uint32_t reversed;
  uint32_t transposed;
  uint32_t reserved;
  float origin[4];
  float ax[4];
  float ay[4];
  float az[4];
  float domain[4];
  float scalars[4];
  uint32_t loop_start;
  uint32_t loop_count;
  uint32_t profile_start;
  uint32_t profile_count;
  uint32_t profile2_start;
  uint32_t profile2_count;
  uint32_t nurbs_start;
  uint32_t nurbs_count;
} CadaclysmBlacksmithGpuFace;

typedef struct CadaclysmBlacksmithGpuSurfaces {
  const struct CadaclysmBlacksmithGpuFace *faces;
  uint32_t face_count;
  uint32_t surface_count;
  const uint32_t *loops;
  uint32_t loops_len;
  const float *points;
  uint32_t points_len;
  const float *profiles;
  uint32_t profiles_len;
  const float *nurbs;
  uint32_t nurbs_len;
  const uint32_t *shared;
  uint32_t shared_len;
  const uint32_t *tiles;
  uint32_t tiles_len;
  const float *tile_domains;
  uint32_t tile_domains_len;
  const float *tile_samples;
  uint32_t tile_samples_len;
  const float *tile_boxes;
  uint32_t tile_boxes_len;
  const float *edges;
  uint32_t edges_len;
  double bounds[6];
  double about[3];
} CadaclysmBlacksmithGpuSurfaces;

typedef struct CadaclysmBlacksmithEdge {

  const char *kind;

  const uint32_t *faces;
  uint32_t face_count;

  const double *segments;
  uint32_t segment_count;
} CadaclysmBlacksmithEdge;

typedef struct CadaclysmBlacksmithPolygonSetView {

  const double *xy;
  uint32_t point_count;

  const uint32_t *ring_sizes;
  uint32_t ring_count;

  const uint32_t *polygon_rings;
  uint32_t polygon_count;
} CadaclysmBlacksmithPolygonSetView;

typedef struct CadaclysmBlacksmithPolygonSetLinesView {

  const double *xy;
  uint32_t point_count;

  const uint32_t *sizes;
  uint32_t count;
} CadaclysmBlacksmithPolygonSetLinesView;

typedef struct CadaclysmBlacksmithRTreeHit {
  uint32_t id;
  double distance;
} CadaclysmBlacksmithRTreeHit;

typedef struct CadaclysmBlacksmithRTreePair {
  uint32_t a;
  uint32_t b;
} CadaclysmBlacksmithRTreePair;

typedef struct CadaclysmBlacksmithSheetRule {
  double thickness;
  double bend_radius;
  double k_factor;
  uint32_t relief;
  double relief_width;
  double relief_depth;
  uint32_t corner;
  double corner_size;
  double miter_gap;
} CadaclysmBlacksmithSheetRule;

typedef struct CadaclysmBlacksmithSheetInfo {
  double thickness;
  uint32_t fixed_face;
  uint32_t bend_count;
} CadaclysmBlacksmithSheetInfo;

typedef struct CadaclysmBlacksmithBendInfo {
  uint32_t a_face;
  uint32_t b_face;
  double radius;
  double angle;
  double axis[6];
  double line[6];
} CadaclysmBlacksmithBendInfo;

typedef struct CadaclysmBlacksmithBendOverride {
  uint32_t face;
  uint32_t kind;
  double value;
} CadaclysmBlacksmithBendOverride;

typedef struct CadaclysmBlacksmithFlatBend {
  double centre[4];
  double start[4];
  double end[4];
  double angle;
  double radius;
  double k_factor;
  uint32_t up;
  double allowance;
  double deduction;
} CadaclysmBlacksmithFlatBend;

typedef struct CadaclysmBlacksmithBend {
  double line[4];
  double angle;
  double radius;
  double k_factor;
} CadaclysmBlacksmithBend;

typedef struct CadaclysmBlacksmithFlatForm {
  uint32_t kind;
  uint32_t lanced;
  double centre[2];
} CadaclysmBlacksmithFlatForm;

typedef struct CadaclysmBlacksmithSubdParts {
  const double *positions;
  uint32_t vertex_count;
  const uint32_t *face_sizes;
  uint32_t face_count;
  const uint32_t *face_indices;
  uint32_t index_count;
  const uint32_t *creases;
  uint32_t crease_count;
  const uint32_t *pins;
  uint32_t pin_count;
  int32_t symmetry_axis;
  double symmetry_tolerance;
  uint32_t selection_kind;
  const uint32_t *selection;
  uint32_t selection_count;
} CadaclysmBlacksmithSubdParts;

typedef struct CadaclysmBlacksmithSubdMesh {
  const double *positions;
  uint32_t vertex_count;
  const double *normals;
  const uint32_t *indices;
  uint32_t index_count;
  const uint32_t *triangle_face;
} CadaclysmBlacksmithSubdMesh;

typedef struct CadaclysmBlacksmithSubdReport {
  uint32_t regular;
  uint32_t refined;
  uint32_t steps;
  uint32_t levels;
  double deviation;
  double g1_angle;
  double deviation_at[3];
  double g1_at[3];
} CadaclysmBlacksmithSubdReport;

typedef struct CadaclysmBlacksmithSubdPacking {
  uint32_t faces;
  uint32_t packed_faces;
} CadaclysmBlacksmithSubdPacking;

typedef struct CadaclysmBlacksmithThicknessMesh {
  const double *positions;
  const double *normals;
  const uint32_t *indices;
  const uint32_t *faces;
  uint32_t vertex_count;
  uint32_t triangle_count;
} CadaclysmBlacksmithThicknessMesh;

typedef struct CadaclysmBlacksmithFaceThickness {
  bool found;
  double thickness;
  double min;
  double max;
  bool uniform;
} CadaclysmBlacksmithFaceThickness;

typedef struct CadaclysmBlacksmithThickness {
  uint32_t body;
  uint32_t vertex;
  uint32_t face;
  double point[3];
  double thickness;
  double opposite[3];
  uint32_t opposite_body;
  uint32_t opposite_face;
  bool knife;
  double exact_thickness;
  double exact_opposite[3];
  double sphere;
} CadaclysmBlacksmithThickness;

typedef struct CadaclysmBlacksmithMeshThickness {
  uint32_t mesh;
  uint32_t vertex;
  double thickness;
  double point[3];
  double opposite[3];
  uint32_t opposite_mesh;
  uint32_t opposite_triangle;
  bool knife;
} CadaclysmBlacksmithMeshThickness;

typedef struct CadaclysmBlacksmithMemberInfo {
  double start[3];
  double end[3];
  double frame[12];
  double length;
  double angle_start;
  double angle_end;
  uint32_t group;
  int32_t rests_start;
  int32_t rests_end;
} CadaclysmBlacksmithMemberInfo;

typedef struct CadaclysmBlacksmithCutGroup {
  double length;
  double angle_low;
  double angle_high;
  double volume;
  uint32_t count;
} CadaclysmBlacksmithCutGroup;

typedef struct CadaclysmBlacksmithNestPlacement {
  double transform[6];
  double angle;
  uint32_t part;
  uint32_t copy;
  uint32_t sheet;
} CadaclysmBlacksmithNestPlacement;

typedef struct CadaclysmBlacksmithStructureCorner {
  double point[3];
  double cap_thickness;
  double cap_offset;
  uint32_t member_count;
  uint32_t rule;
  int32_t top;
  int32_t cap_inward;
} CadaclysmBlacksmithStructureCorner;

const char *cadaclysm_blacksmith_last_error(void);

const char *cadaclysm_blacksmith_version(void);

bool cadaclysm_blacksmith_parse_colour(const char *text, double *out);

bool cadaclysm_blacksmith_option_set(const char *name,
                                     double value);

bool cadaclysm_blacksmith_option_get(const char *name, double *out);

void cadaclysm_blacksmith_solid_free(struct CadaclysmBlacksmithSolid *solid);

void cadaclysm_blacksmith_profile_free(struct CadaclysmBlacksmithProfile *profile);

struct CadaclysmBlacksmithAnimation *cadaclysm_blacksmith_animation_new(void);

struct CadaclysmBlacksmithAnimation *cadaclysm_blacksmith_animation_clone(const struct CadaclysmBlacksmithAnimation *animation);

int32_t cadaclysm_blacksmith_animation_add_track(struct CadaclysmBlacksmithAnimation *animation,
                                                 const char *target,
                                                 uint32_t channel,
                                                 uint32_t mode,
                                                 const double *times,
                                                 const double *values,
                                                 uint32_t count,
                                                 uint32_t dimension);

bool cadaclysm_blacksmith_animation_set_pivot(struct CadaclysmBlacksmithAnimation *animation,
                                              uint32_t track,
                                              const double *pivot3,
                                              const double *axis3);

uint32_t cadaclysm_blacksmith_animation_track_count(const struct CadaclysmBlacksmithAnimation *animation);

uint32_t cadaclysm_blacksmith_animation_target_count(const struct CadaclysmBlacksmithAnimation *animation);

double cadaclysm_blacksmith_animation_duration(const struct CadaclysmBlacksmithAnimation *animation);

const char *cadaclysm_blacksmith_animation_target(const struct CadaclysmBlacksmithAnimation *animation,
                                                  uint32_t i);

const char *cadaclysm_blacksmith_animation_track_target(const struct CadaclysmBlacksmithAnimation *animation,
                                                        uint32_t track);

uint32_t cadaclysm_blacksmith_animation_track_channel(const struct CadaclysmBlacksmithAnimation *animation,
                                                      uint32_t track);

uint32_t cadaclysm_blacksmith_animation_track_mode(const struct CadaclysmBlacksmithAnimation *animation,
                                                   uint32_t track);

uint32_t cadaclysm_blacksmith_animation_track_count_keys(const struct CadaclysmBlacksmithAnimation *animation,
                                                         uint32_t track);

uint32_t cadaclysm_blacksmith_animation_track_dimension(const struct CadaclysmBlacksmithAnimation *animation,
                                                        uint32_t track);

bool cadaclysm_blacksmith_animation_track_pivot(const struct CadaclysmBlacksmithAnimation *animation,
                                                uint32_t track,
                                                double *out6);

bool cadaclysm_blacksmith_animation_track_keys(const struct CadaclysmBlacksmithAnimation *animation,
                                               uint32_t track,
                                               double *times,
                                               uint32_t times_len,
                                               double *values,
                                               uint32_t values_len);

bool cadaclysm_blacksmith_animation_track_value_at(const struct CadaclysmBlacksmithAnimation *animation,
                                                   uint32_t track,
                                                   double t,
                                                   double *out,
                                                   uint32_t out_len);

uint32_t cadaclysm_blacksmith_animation_values_size(const struct CadaclysmBlacksmithAnimation *animation);

bool cadaclysm_blacksmith_animation_values_at(const struct CadaclysmBlacksmithAnimation *animation,
                                              double t,
                                              double *out,
                                              uint32_t out_len);

bool cadaclysm_blacksmith_animation_placement_at(const struct CadaclysmBlacksmithAnimation *animation,
                                                 uint32_t target,
                                                 double t,
                                                 double *out16);

bool cadaclysm_blacksmith_animation_camera_at(const struct CadaclysmBlacksmithAnimation *animation,
                                              double t,
                                              double *out6);

int32_t cadaclysm_blacksmith_animation_add_camera_path(struct CadaclysmBlacksmithAnimation *animation,
                                                       const char *target,
                                                       const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                       double start,
                                                       double end,
                                                       uint32_t keys,
                                                       double look_ahead,
                                                       uint32_t mode);

void cadaclysm_blacksmith_animation_free(struct CadaclysmBlacksmithAnimation *animation);

struct CadaclysmBlacksmithCancel *cadaclysm_blacksmith_cancel_new(double timeout_seconds);

void cadaclysm_blacksmith_cancel_trigger(const struct CadaclysmBlacksmithCancel *cancel);

bool cadaclysm_blacksmith_cancel_triggered(const struct CadaclysmBlacksmithCancel *cancel);

void cadaclysm_blacksmith_cancel_free(struct CadaclysmBlacksmithCancel *cancel);

void cadaclysm_blacksmith_cancel_arm(const struct CadaclysmBlacksmithCancel *cancel);

void cadaclysm_blacksmith_cancel_disarm(void);

bool cadaclysm_blacksmith_last_error_cancelled(void);

void cadaclysm_blacksmith_set_thread_count(uint32_t count);

uint32_t cadaclysm_blacksmith_thread_count(void);

bool cadaclysm_blacksmith_edge_point_at_length(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t edge,
                                               double s,
                                               double accuracy,
                                               struct CadaclysmBlacksmithAt *out);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_edge_divide_by_count(const struct CadaclysmBlacksmithSolid *solid,
                                                                             uint32_t edge,
                                                                             uint32_t n,
                                                                             double accuracy);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_edge_divide_by_length(const struct CadaclysmBlacksmithSolid *solid,
                                                                              uint32_t edge,
                                                                              double step,
                                                                              double accuracy);

bool cadaclysm_blacksmith_profile_point_at_length(const struct CadaclysmBlacksmithProfile *profile,
                                                  double s,
                                                  double accuracy,
                                                  struct CadaclysmBlacksmithAt *out);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_profile_divide_by_count(const struct CadaclysmBlacksmithProfile *profile,
                                                                                uint32_t n,
                                                                                double accuracy);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_profile_divide_by_length(const struct CadaclysmBlacksmithProfile *profile,
                                                                                 double step,
                                                                                 double accuracy);

uint32_t cadaclysm_blacksmith_samples_count(const struct CadaclysmBlacksmithSamples *samples);

bool cadaclysm_blacksmith_samples_at(const struct CadaclysmBlacksmithSamples *samples,
                                     uint32_t i,
                                     struct CadaclysmBlacksmithAt *out);

void cadaclysm_blacksmith_samples_free(struct CadaclysmBlacksmithSamples *samples);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_named(const struct CadaclysmBlacksmithSolid *solid,
                                                            const char *name);

const char *cadaclysm_blacksmith_solid_name(const struct CadaclysmBlacksmithSolid *solid);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_material(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const char *material);

const char *cadaclysm_blacksmith_solid_material(const struct CadaclysmBlacksmithSolid *solid);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_styled(const struct CadaclysmBlacksmithSolid *solid,
                                                             const char *location,
                                                             const char *identification);

const char *cadaclysm_blacksmith_solid_style_location(const struct CadaclysmBlacksmithSolid *solid);

const char *cadaclysm_blacksmith_solid_style_identification(const struct CadaclysmBlacksmithSolid *solid);

struct CadaclysmBlacksmithAssembly *cadaclysm_blacksmith_assembly_new(const char *name);

void cadaclysm_blacksmith_assembly_free(struct CadaclysmBlacksmithAssembly *assembly);

const char *cadaclysm_blacksmith_assembly_name(const struct CadaclysmBlacksmithAssembly *assembly);

char *cadaclysm_blacksmith_assembly_place_solid(struct CadaclysmBlacksmithAssembly *assembly,
                                                const struct CadaclysmBlacksmithSolid *solid,
                                                const double *frame,
                                                const char *name);

char *cadaclysm_blacksmith_assembly_place_assembly(struct CadaclysmBlacksmithAssembly *assembly,
                                                   const struct CadaclysmBlacksmithAssembly *placed,
                                                   const double *frame,
                                                   const char *name);

char *cadaclysm_blacksmith_assembly_step(const struct CadaclysmBlacksmithAssembly *assembly,
                                         const char *schema,
                                         uint32_t unit);

uint8_t *cadaclysm_blacksmith_assembly_3dm_bytes(const struct CadaclysmBlacksmithAssembly *assembly,
                                                 uint32_t unit,
                                                 size_t *len);

bool cadaclysm_blacksmith_assembly_3dm(const struct CadaclysmBlacksmithAssembly *assembly,
                                       const char *path,
                                       uint32_t unit);

bool cadaclysm_blacksmith_assembly_link(struct CadaclysmBlacksmithAssembly *assembly,
                                        const char *name,
                                        const char *const *placements,
                                        size_t placement_count);

bool cadaclysm_blacksmith_assembly_joint(struct CadaclysmBlacksmithAssembly *assembly,
                                         const char *name,
                                         const char *start,
                                         const char *end);

bool cadaclysm_blacksmith_assembly_pair(struct CadaclysmBlacksmithAssembly *assembly,
                                        const char *joint,
                                        const char *kind,
                                        const double *frame,
                                        const double *end_frame,
                                        const double *lower,
                                        const double *upper,
                                        const bool *has_lower,
                                        const bool *has_upper,
                                        size_t freedom_count,
                                        double pitch);

bool cadaclysm_blacksmith_assembly_pair_with(struct CadaclysmBlacksmithAssembly *assembly,
                                             const char *joint,
                                             const char *kind,
                                             const double *frame,
                                             const double *end_frame,
                                             const double *lower,
                                             const double *upper,
                                             const bool *has_lower,
                                             const bool *has_upper,
                                             size_t freedom_count,
                                             const double *params,
                                             size_t param_count);

bool cadaclysm_blacksmith_assembly_state(struct CadaclysmBlacksmithAssembly *assembly,
                                         const char *name,
                                         const char *const *joints,
                                         const uint32_t *counts,
                                         const double *values,
                                         size_t row_count);

bool cadaclysm_blacksmith_assembly_sequence(struct CadaclysmBlacksmithAssembly *assembly,
                                            const char *name,
                                            const char *const *states,
                                            const double *ts,
                                            const char *const *interpolations,
                                            size_t count,
                                            bool seconds);

bool cadaclysm_blacksmith_assembly_base(struct CadaclysmBlacksmithAssembly *assembly,
                                        const char *link);

struct CadaclysmBlacksmithAssembly *cadaclysm_blacksmith_assembly_posed(const struct CadaclysmBlacksmithAssembly *assembly,
                                                                        const char *const *joints,
                                                                        const uint32_t *counts,
                                                                        const double *values,
                                                                        size_t row_count,
                                                                        const char *state,
                                                                        const char *ground);

bool cadaclysm_blacksmith_assembly_part_placements(const struct CadaclysmBlacksmithAssembly *assembly,
                                                   double *out,
                                                   size_t out_len);

bool cadaclysm_blacksmith_assembly_posed_placements(const struct CadaclysmBlacksmithAssembly *assembly,
                                                    const char *const *joints,
                                                    const uint32_t *counts,
                                                    const double *values,
                                                    size_t row_count,
                                                    const char *state,
                                                    const char *ground,
                                                    double *out,
                                                    size_t out_len);

uint32_t cadaclysm_blacksmith_assembly_part_count(const struct CadaclysmBlacksmithAssembly *assembly);

char *cadaclysm_blacksmith_assembly_part_path(const struct CadaclysmBlacksmithAssembly *assembly,
                                              uint32_t i);

char *cadaclysm_blacksmith_assembly_mass_properties(const struct CadaclysmBlacksmithAssembly *assembly,
                                                    double density,
                                                    const char *densities_json,
                                                    double accuracy);

bool cadaclysm_blacksmith_assembly_set_property(const struct CadaclysmBlacksmithAssembly *assembly,
                                                const char *key,
                                                const char *value_json);

char *cadaclysm_blacksmith_assembly_properties(const struct CadaclysmBlacksmithAssembly *assembly);

char *cadaclysm_blacksmith_assembly_bom(const struct CadaclysmBlacksmithAssembly *assembly,
                                        const char *mode,
                                        const char *group_by,
                                        const char *columns_json,
                                        bool csv);

struct CadaclysmBlacksmithSweptClashes *cadaclysm_blacksmith_assembly_swept_clash(const struct CadaclysmBlacksmithAssembly *assembly,
                                                                                  const char *const *joints,
                                                                                  const uint32_t *counts,
                                                                                  size_t joint_count,
                                                                                  const double *values,
                                                                                  uint32_t key_count,
                                                                                  const char *ground,
                                                                                  double tolerance,
                                                                                  double clearance,
                                                                                  double resolution,
                                                                                  uint32_t max_steps,
                                                                                  const uint32_t *allowed,
                                                                                  uint32_t allowed_count,
                                                                                  bool joined);

uint32_t cadaclysm_blacksmith_pair_freedom_count(const char *kind);

int32_t cadaclysm_blacksmith_assembly_expand(struct CadaclysmBlacksmithAssembly *assembly,
                                             const char *placement);

int32_t cadaclysm_blacksmith_assembly_explode_step(struct CadaclysmBlacksmithAssembly *assembly,
                                                   const char *explode,
                                                   const char *const *components,
                                                   size_t count,
                                                   uint32_t kind,
                                                   const double *direction3,
                                                   const double *pivot3,
                                                   double amount);

bool cadaclysm_blacksmith_assembly_rescale(struct CadaclysmBlacksmithAssembly *assembly,
                                           double factor);

uint32_t cadaclysm_blacksmith_assembly_explode_step_count(const struct CadaclysmBlacksmithAssembly *assembly,
                                                          const char *explode);

bool cadaclysm_blacksmith_assembly_exploded_placements(const struct CadaclysmBlacksmithAssembly *assembly,
                                                       const char *explode,
                                                       double t,
                                                       double *out,
                                                       size_t out_len);

size_t cadaclysm_blacksmith_assembly_explode_trail(const struct CadaclysmBlacksmithAssembly *assembly,
                                                   const char *explode,
                                                   uint32_t part,
                                                   double *out,
                                                   size_t out_len);

struct CadaclysmBlacksmithAnimation *cadaclysm_blacksmith_assembly_explode_animation(const struct CadaclysmBlacksmithAssembly *assembly,
                                                                                     const char *explode,
                                                                                     double seconds_per_step);

struct CadaclysmBlacksmithTool *cadaclysm_blacksmith_tool_flat(uint32_t number,
                                                               double diameter,
                                                               double flute_length,
                                                               double feed,
                                                               double plunge,
                                                               double rpm);

struct CadaclysmBlacksmithTool *cadaclysm_blacksmith_tool_ball(uint32_t number,
                                                               double diameter,
                                                               double flute_length,
                                                               double feed,
                                                               double plunge,
                                                               double rpm);

struct CadaclysmBlacksmithTool *cadaclysm_blacksmith_tool_drill(uint32_t number,
                                                                double diameter,
                                                                double flute_length,
                                                                double feed,
                                                                double rpm);

struct CadaclysmBlacksmithTool *cadaclysm_blacksmith_tool_vbit(uint32_t number,
                                                               double diameter,
                                                               double angle,
                                                               double flute_length,
                                                               double feed,
                                                               double plunge,
                                                               double rpm);

struct CadaclysmBlacksmithTool *cadaclysm_blacksmith_tool_with_ramp_angle(const struct CadaclysmBlacksmithTool *t,
                                                                          double angle);

void cadaclysm_blacksmith_tool_free(struct CadaclysmBlacksmithTool *t);

uint32_t cadaclysm_blacksmith_tool_number(const struct CadaclysmBlacksmithTool *t);

const char *cadaclysm_blacksmith_tool_shape(const struct CadaclysmBlacksmithTool *t);

double cadaclysm_blacksmith_tool_diameter(const struct CadaclysmBlacksmithTool *t);

double cadaclysm_blacksmith_tool_flute_length(const struct CadaclysmBlacksmithTool *t);

double cadaclysm_blacksmith_tool_angle(const struct CadaclysmBlacksmithTool *t);

double cadaclysm_blacksmith_tool_corner_radius(const struct CadaclysmBlacksmithTool *t);

bool cadaclysm_blacksmith_job_stock(const struct CadaclysmBlacksmithJob *j,
                                    double *min,
                                    double *max);

struct CadaclysmBlacksmithStock *cadaclysm_blacksmith_stock_box(double min_x,
                                                                double min_y,
                                                                double min_z,
                                                                double max_x,
                                                                double max_y,
                                                                double max_z);

struct CadaclysmBlacksmithStock *cadaclysm_blacksmith_stock_around(const struct CadaclysmBlacksmithSolid *s,
                                                                   double margin);

void cadaclysm_blacksmith_stock_free(struct CadaclysmBlacksmithStock *s);

struct CadaclysmBlacksmithJob *cadaclysm_blacksmith_job_new(const struct CadaclysmBlacksmithStock *stock,
                                                            double safe_z);

bool cadaclysm_blacksmith_job_set_clearance(struct CadaclysmBlacksmithJob *j, double clearance);

bool cadaclysm_blacksmith_job_set_tolerance(struct CadaclysmBlacksmithJob *j, double tolerance);

bool cadaclysm_blacksmith_job_set_spindle_dwell(struct CadaclysmBlacksmithJob *j, double seconds);

bool cadaclysm_blacksmith_job_set_name(struct CadaclysmBlacksmithJob *j, const char *name);

bool cadaclysm_blacksmith_job_set_resolution(struct CadaclysmBlacksmithJob *j, double resolution);

bool cadaclysm_blacksmith_job_face(struct CadaclysmBlacksmithJob *j,
                                   const struct CadaclysmBlacksmithTool *t,
                                   double z,
                                   double stepover,
                                   double stepdown);

bool cadaclysm_blacksmith_job_contour(struct CadaclysmBlacksmithJob *j,
                                      const struct CadaclysmBlacksmithTool *t,
                                      const struct CadaclysmBlacksmithProfile *p,
                                      double top,
                                      double bottom,
                                      uint32_t side,
                                      double stepdown,
                                      bool climb,
                                      bool open);

bool cadaclysm_blacksmith_job_chamfer(struct CadaclysmBlacksmithJob *j,
                                      const struct CadaclysmBlacksmithTool *t,
                                      const struct CadaclysmBlacksmithProfile *p,
                                      double top,
                                      double width,
                                      double tip_offset,
                                      uint32_t side,
                                      double stepdown,
                                      bool climb,
                                      bool open);

bool cadaclysm_blacksmith_job_pocket(struct CadaclysmBlacksmithJob *j,
                                     const struct CadaclysmBlacksmithTool *t,
                                     const struct CadaclysmBlacksmithProfile *p,
                                     double top,
                                     double bottom,
                                     double stepover,
                                     double stepdown);

bool cadaclysm_blacksmith_job_drill(struct CadaclysmBlacksmithJob *j,
                                    const struct CadaclysmBlacksmithTool *t,
                                    const double *xy,
                                    size_t count,
                                    double top,
                                    double bottom,
                                    double peck);

struct CadaclysmBlacksmithPrograms *cadaclysm_blacksmith_job_gcode(const struct CadaclysmBlacksmithJob *j);

struct CadaclysmBlacksmithPrograms *cadaclysm_blacksmith_job_camotics(const struct CadaclysmBlacksmithJob *j,
                                                                      const char *stem);

void cadaclysm_blacksmith_job_free(struct CadaclysmBlacksmithJob *j);

uint32_t cadaclysm_blacksmith_programs_count(const struct CadaclysmBlacksmithPrograms *l);

uint32_t cadaclysm_blacksmith_programs_tool(const struct CadaclysmBlacksmithPrograms *l,
                                            uint32_t i);

const char *cadaclysm_blacksmith_programs_name(const struct CadaclysmBlacksmithPrograms *l,
                                               uint32_t i);

const char *cadaclysm_blacksmith_programs_text(const struct CadaclysmBlacksmithPrograms *l,
                                               uint32_t i);

void cadaclysm_blacksmith_programs_free(struct CadaclysmBlacksmithPrograms *l);

struct CadaclysmBlacksmithReport *cadaclysm_blacksmith_job_machine(struct CadaclysmBlacksmithJob *j,
                                                                   const struct CadaclysmBlacksmithSolid *part,
                                                                   const struct CadaclysmBlacksmithTool *end_mill,
                                                                   const struct CadaclysmBlacksmithTool *const *drills,
                                                                   size_t drill_count,
                                                                   double stepover,
                                                                   double stepdown,
                                                                   double skin,
                                                                   double peck);

struct CadaclysmBlacksmithReport *cadaclysm_blacksmith_job_machine_with(struct CadaclysmBlacksmithJob *j,
                                                                        const struct CadaclysmBlacksmithSolid *part,
                                                                        const struct CadaclysmBlacksmithTool *const *end_mills,
                                                                        size_t end_mill_count,
                                                                        const struct CadaclysmBlacksmithTool *const *drills,
                                                                        size_t drill_count,
                                                                        double stepover,
                                                                        double stepdown,
                                                                        double skin,
                                                                        double peck);

struct CadaclysmBlacksmithReport *cadaclysm_blacksmith_job_machine_relieved(struct CadaclysmBlacksmithJob *j,
                                                                            const struct CadaclysmBlacksmithSolid *part,
                                                                            const struct CadaclysmBlacksmithTool *const *end_mills,
                                                                            size_t end_mill_count,
                                                                            const struct CadaclysmBlacksmithTool *const *drills,
                                                                            size_t drill_count,
                                                                            double stepover,
                                                                            double stepdown,
                                                                            double skin,
                                                                            double peck,
                                                                            bool corner_relief);

uint32_t cadaclysm_blacksmith_report_count(const struct CadaclysmBlacksmithReport *r);

const char *cadaclysm_blacksmith_report_kind(const struct CadaclysmBlacksmithReport *r, uint32_t i);

bool cadaclysm_blacksmith_report_at(const struct CadaclysmBlacksmithReport *r,
                                    uint32_t i,
                                    double *out);

double cadaclysm_blacksmith_report_size(const struct CadaclysmBlacksmithReport *r, uint32_t i);

double cadaclysm_blacksmith_report_top(const struct CadaclysmBlacksmithReport *r, uint32_t i);

double cadaclysm_blacksmith_report_bottom(const struct CadaclysmBlacksmithReport *r, uint32_t i);

const char *cadaclysm_blacksmith_report_reason(const struct CadaclysmBlacksmithReport *r,
                                               uint32_t i);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_report_region(const struct CadaclysmBlacksmithReport *r,
                                                                          uint32_t i);

const char *cadaclysm_blacksmith_report_text(const struct CadaclysmBlacksmithReport *r);

void cadaclysm_blacksmith_report_free(struct CadaclysmBlacksmithReport *r);

struct CadaclysmBlacksmithOperations *cadaclysm_blacksmith_job_operations(const struct CadaclysmBlacksmithJob *j);

uint32_t cadaclysm_blacksmith_operations_count(const struct CadaclysmBlacksmithOperations *l);

const char *cadaclysm_blacksmith_operations_kind(const struct CadaclysmBlacksmithOperations *l,
                                                 uint32_t i);

uint32_t cadaclysm_blacksmith_operations_tool(const struct CadaclysmBlacksmithOperations *l,
                                              uint32_t i);

uint32_t cadaclysm_blacksmith_operations_param_count(const struct CadaclysmBlacksmithOperations *l,
                                                     uint32_t i);

const char *cadaclysm_blacksmith_operations_param_name(const struct CadaclysmBlacksmithOperations *l,
                                                       uint32_t i,
                                                       uint32_t k);

double cadaclysm_blacksmith_operations_param_value(const struct CadaclysmBlacksmithOperations *l,
                                                   uint32_t i,
                                                   uint32_t k);

void cadaclysm_blacksmith_operations_free(struct CadaclysmBlacksmithOperations *l);

struct CadaclysmBlacksmithCuttingTable *cadaclysm_blacksmith_cutting_table_new(bool starter);

bool cadaclysm_blacksmith_cutting_table_set(struct CadaclysmBlacksmithCuttingTable *t,
                                            const char *material,
                                            const char *tool_material,
                                            double surface_speed,
                                            double chip_load);

double cadaclysm_blacksmith_cutting_table_rpm(const struct CadaclysmBlacksmithCuttingTable *t,
                                              const char *material,
                                              const char *tool_material,
                                              double diameter,
                                              double max_rpm);

double cadaclysm_blacksmith_cutting_table_feed(const struct CadaclysmBlacksmithCuttingTable *t,
                                               const char *material,
                                               const char *tool_material,
                                               double diameter,
                                               uint32_t flutes,
                                               double max_rpm,
                                               double max_feed);

struct CadaclysmBlacksmithTool *cadaclysm_blacksmith_cutting_table_tool(const struct CadaclysmBlacksmithCuttingTable *t,
                                                                        const struct CadaclysmBlacksmithTool *tool,
                                                                        const char *material,
                                                                        const char *tool_material,
                                                                        uint32_t flutes,
                                                                        double max_rpm,
                                                                        double max_feed);

void cadaclysm_blacksmith_cutting_table_free(struct CadaclysmBlacksmithCuttingTable *t);

struct CadaclysmBlacksmithMachiningTime *cadaclysm_blacksmith_job_machining_time(const struct CadaclysmBlacksmithJob *j,
                                                                                 double rapid_rate,
                                                                                 double max_feed,
                                                                                 double max_rpm,
                                                                                 double tool_change,
                                                                                 double acceleration);

uint32_t cadaclysm_blacksmith_machining_time_count(const struct CadaclysmBlacksmithMachiningTime *l);

const char *cadaclysm_blacksmith_machining_time_kind(const struct CadaclysmBlacksmithMachiningTime *l,
                                                     uint32_t i);

uint32_t cadaclysm_blacksmith_machining_time_tool(const struct CadaclysmBlacksmithMachiningTime *l,
                                                  uint32_t i);

uint32_t cadaclysm_blacksmith_machining_time_figure_count(const struct CadaclysmBlacksmithMachiningTime *l,
                                                          uint32_t i);

const char *cadaclysm_blacksmith_machining_time_figure_name(const struct CadaclysmBlacksmithMachiningTime *l,
                                                            uint32_t i,
                                                            uint32_t k);

double cadaclysm_blacksmith_machining_time_figure_value(const struct CadaclysmBlacksmithMachiningTime *l,
                                                        uint32_t i,
                                                        uint32_t k);

double cadaclysm_blacksmith_machining_time_total(const struct CadaclysmBlacksmithMachiningTime *l);

uint32_t cadaclysm_blacksmith_machining_time_tool_changes(const struct CadaclysmBlacksmithMachiningTime *l);

const char *cadaclysm_blacksmith_machining_time_sheet(const struct CadaclysmBlacksmithMachiningTime *l);

void cadaclysm_blacksmith_machining_time_free(struct CadaclysmBlacksmithMachiningTime *l);

uint64_t cadaclysm_blacksmith_solid_checksum(const struct CadaclysmBlacksmithSolid *solid);

uint64_t cadaclysm_blacksmith_solid_memory_estimate(const struct CadaclysmBlacksmithSolid *solid);

uint64_t cadaclysm_blacksmith_nurbs_curve_checksum(const struct CadaclysmBlacksmithNurbsCurve *curve);

uint64_t cadaclysm_blacksmith_nurbs_curve_memory_estimate(const struct CadaclysmBlacksmithNurbsCurve *curve);

uint64_t cadaclysm_blacksmith_nurbs_surface_checksum(const struct CadaclysmBlacksmithNurbsSurface *surface);

uint64_t cadaclysm_blacksmith_nurbs_surface_memory_estimate(const struct CadaclysmBlacksmithNurbsSurface *surface);

uint64_t cadaclysm_blacksmith_triangle_mesh_checksum(const struct CadaclysmBlacksmithTriangleMesh *mesh);

uint64_t cadaclysm_blacksmith_triangle_mesh_memory_estimate(const struct CadaclysmBlacksmithTriangleMesh *mesh);

struct CadaclysmBlacksmithClashes *cadaclysm_blacksmith_collider_clash(struct CadaclysmBlacksmithCollider *collider,
                                                                       const double *frames,
                                                                       uint32_t frame_count,
                                                                       double clearance,
                                                                       uint32_t share_k,
                                                                       uint32_t share_n);

struct CadaclysmBlacksmithClashes *cadaclysm_blacksmith_clash(const struct CadaclysmBlacksmithSolid *const *a,
                                                              uint32_t a_count,
                                                              const struct CadaclysmBlacksmithSolid *const *b,
                                                              uint32_t b_count,
                                                              double tolerance,
                                                              double clearance,
                                                              const uint32_t *allowed,
                                                              uint32_t allowed_count);

void cadaclysm_blacksmith_clashes_free(struct CadaclysmBlacksmithClashes *clashes);

uint32_t cadaclysm_blacksmith_clashes_count(const struct CadaclysmBlacksmithClashes *clashes);

bool cadaclysm_blacksmith_clashes_at(const struct CadaclysmBlacksmithClashes *clashes,
                                     uint32_t i,
                                     struct CadaclysmBlacksmithClash *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_clashes_solid(const struct CadaclysmBlacksmithClashes *clashes,
                                                                    uint32_t i);

struct CadaclysmBlacksmithIntersection *cadaclysm_blacksmith_clashes_intersect(const struct CadaclysmBlacksmithClashes *clashes,
                                                                               uint32_t i);

double cadaclysm_blacksmith_face_round_radius(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t face);

double cadaclysm_blacksmith_face_chamfer_distance(const struct CadaclysmBlacksmithSolid *solid,
                                                  uint32_t face);

uint32_t cadaclysm_blacksmith_edge_bezier_count(const struct CadaclysmBlacksmithSolid *solid,
                                                double tolerance);

bool cadaclysm_blacksmith_edge_beziers(const struct CadaclysmBlacksmithSolid *solid,
                                       double tolerance,
                                       double *out);

uint32_t cadaclysm_blacksmith_isocurve_bezier_count(const struct CadaclysmBlacksmithSolid *solid,
                                                    uint32_t density,
                                                    double tolerance);

bool cadaclysm_blacksmith_isocurve_beziers(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t density,
                                           double tolerance,
                                           double *out);

uint8_t *cadaclysm_blacksmith_mesh_file(const struct CadaclysmBlacksmithSolid *const *solids,
                                        size_t count,
                                        const char *format,
                                        const char *const *names,
                                        const double *looks,
                                        double tolerance,
                                        size_t *len);

uint8_t *cadaclysm_blacksmith_triangle_mesh_file(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                 const char *format,
                                                 const char *name,
                                                 size_t *len);

uint8_t *cadaclysm_blacksmith_triangle_mesh_coloured_file(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                          const double *colours,
                                                          size_t colour_count,
                                                          const char *format,
                                                          const char *name,
                                                          size_t *len);

uint32_t cadaclysm_blacksmith_pattern_rectangular(const double *direction1,
                                                  uint32_t count1,
                                                  double spacing1,
                                                  const double *direction2,
                                                  uint32_t count2,
                                                  double spacing2,
                                                  bool symmetric,
                                                  const uint32_t *skip,
                                                  uint32_t skip_count,
                                                  double *out);

uint32_t cadaclysm_blacksmith_pattern_circular(const double *axis,
                                               uint32_t count,
                                               double angle,
                                               bool symmetric,
                                               const uint32_t *skip,
                                               uint32_t skip_count,
                                               double *out);

uint32_t cadaclysm_blacksmith_pattern_along(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                            uint32_t count,
                                            double spacing,
                                            uint32_t orient,
                                            const uint32_t *skip,
                                            uint32_t skip_count,
                                            double *out);

uint32_t cadaclysm_blacksmith_pattern_mirror(const double *plane,
                                             double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_pattern(const struct CadaclysmBlacksmithSolid *solid,
                                                              const double *transforms,
                                                              uint32_t count,
                                                              double tolerance,
                                                              double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_pattern_feature(const struct CadaclysmBlacksmithSolid *solid,
                                                                      const struct CadaclysmBlacksmithSolid *tool,
                                                                      uint32_t op,
                                                                      const double *transforms,
                                                                      uint32_t count,
                                                                      double tolerance,
                                                                      double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_hole(const struct CadaclysmBlacksmithSolid *solid,
                                                           const double *points,
                                                           uint32_t count,
                                                           double diameter,
                                                           const double *direction,
                                                           uint32_t extent,
                                                           double depth,
                                                           double tip_angle,
                                                           uint32_t face,
                                                           uint32_t head,
                                                           double head_diameter,
                                                           double head_depth,
                                                           double head_angle,
                                                           double tolerance,
                                                           double *report_out,
                                                           double *bottoms_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_hole_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                                const double *points,
                                                                uint32_t count,
                                                                double diameter,
                                                                const double *direction,
                                                                uint32_t extent,
                                                                double depth,
                                                                double tip_angle,
                                                                uint32_t face,
                                                                uint32_t head,
                                                                double head_diameter,
                                                                double head_depth,
                                                                double head_angle,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rib(const struct CadaclysmBlacksmithSolid *solid,
                                                          const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                          const double *plane,
                                                          double thickness,
                                                          uint32_t side,
                                                          const double *toward,
                                                          double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rib_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                               const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                               const double *plane,
                                                               double thickness,
                                                               uint32_t side,
                                                               const double *toward,
                                                               double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rib_revolved(const struct CadaclysmBlacksmithSolid *solid,
                                                                   const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                   const double *axis,
                                                                   double angle,
                                                                   const double *toward,
                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rib_revolved_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                                        const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                        const double *axis,
                                                                        double angle,
                                                                        const double *toward,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_web(const struct CadaclysmBlacksmithSolid *solid,
                                                          const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                          uint32_t count,
                                                          const double *plane,
                                                          double thickness,
                                                          uint32_t side,
                                                          double depth,
                                                          bool both_ways,
                                                          double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_web_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                               const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                               uint32_t count,
                                                               const double *plane,
                                                               double thickness,
                                                               uint32_t side,
                                                               double depth,
                                                               bool both_ways,
                                                               double tolerance);

bool cadaclysm_blacksmith_thread_record_form(const struct CadaclysmBlacksmithSolid *solid,
                                             uint32_t face,
                                             double *out);

uint32_t cadaclysm_blacksmith_thread_size_count(void);

const char *cadaclysm_blacksmith_thread_size_at(uint32_t index, double *out);

const char *cadaclysm_blacksmith_thread_size_size(uint32_t index);

int32_t cadaclysm_blacksmith_thread_size_find(const char *designation);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_thread(const struct CadaclysmBlacksmithSolid *solid,
                                                             uint32_t face,
                                                             const char *designation,
                                                             double pitch,
                                                             double diameter,
                                                             double angle,
                                                             double length,
                                                             double offset,
                                                             uint32_t flags,
                                                             double tolerance,
                                                             double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_thread_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                                  uint32_t face,
                                                                  const char *designation,
                                                                  double pitch,
                                                                  double diameter,
                                                                  double angle,
                                                                  double length,
                                                                  double offset,
                                                                  uint32_t flags,
                                                                  double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_cosmetic_thread(const struct CadaclysmBlacksmithSolid *solid,
                                                                      uint32_t face,
                                                                      const char *designation,
                                                                      double pitch,
                                                                      double diameter,
                                                                      double length,
                                                                      double offset,
                                                                      uint32_t flags,
                                                                      double tolerance);

bool cadaclysm_blacksmith_thread_record(const struct CadaclysmBlacksmithSolid *solid,
                                        uint32_t face,
                                        double *out,
                                        const char **designation_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_hole_threaded(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const double *points,
                                                                    uint32_t count,
                                                                    double diameter,
                                                                    const double *direction,
                                                                    uint32_t extent,
                                                                    double depth,
                                                                    double tip_angle,
                                                                    uint32_t face,
                                                                    uint32_t head,
                                                                    double head_diameter,
                                                                    double head_depth,
                                                                    double head_angle,
                                                                    const char *designation,
                                                                    double thread_depth,
                                                                    uint32_t flags,
                                                                    double tolerance,
                                                                    double *report_out,
                                                                    double *bottoms_out,
                                                                    double *thread_depths_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_hole_threaded_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                                         const double *points,
                                                                         uint32_t count,
                                                                         double diameter,
                                                                         const double *direction,
                                                                         uint32_t extent,
                                                                         double depth,
                                                                         double tip_angle,
                                                                         uint32_t face,
                                                                         uint32_t head,
                                                                         double head_diameter,
                                                                         double head_depth,
                                                                         double head_angle,
                                                                         const char *designation,
                                                                         double thread_depth,
                                                                         uint32_t flags,
                                                                         double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_dome(const struct CadaclysmBlacksmithSolid *solid,
                                                           uint32_t face,
                                                           double height,
                                                           uint32_t shape,
                                                           bool inward,
                                                           double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_dome_with(const struct CadaclysmBlacksmithSolid *solid,
                                                                uint32_t face,
                                                                double height,
                                                                uint32_t shape,
                                                                bool inward,
                                                                bool continuous,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_slot(const struct CadaclysmBlacksmithSolid *solid,
                                                           uint32_t face,
                                                           const double *centre,
                                                           const double *direction,
                                                           double length,
                                                           uint32_t start_face,
                                                           uint32_t end_face,
                                                           uint32_t kind,
                                                           const double *dims,
                                                           double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_groove(const struct CadaclysmBlacksmithSolid *solid,
                                                             uint32_t face,
                                                             const double *at,
                                                             uint32_t kind,
                                                             const double *dims,
                                                             double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fill_pattern(const struct CadaclysmBlacksmithSolid *solid,
                                                                   uint32_t face,
                                                                   const struct CadaclysmBlacksmithSolid *tool,
                                                                   uint32_t op,
                                                                   uint32_t layout,
                                                                   double spacing,
                                                                   double margin,
                                                                   double angle,
                                                                   const double *origin,
                                                                   double tolerance,
                                                                   uint32_t *counts_out);

bool cadaclysm_blacksmith_hole_series(const struct CadaclysmBlacksmithSolid *const *solids,
                                      size_t count,
                                      const double *point,
                                      const double *direction,
                                      double start_diameter,
                                      uint32_t head,
                                      double head_diameter,
                                      double head_depth,
                                      double head_angle,
                                      double middle_diameter,
                                      double end_diameter,
                                      double end_depth,
                                      double tip_angle,
                                      double tolerance,
                                      struct CadaclysmBlacksmithSolid **out,
                                      uint32_t *roles_out,
                                      double *entries_out);

bool cadaclysm_blacksmith_hole_series_threaded(const struct CadaclysmBlacksmithSolid *const *solids,
                                               size_t count,
                                               const double *point,
                                               const double *direction,
                                               double start_diameter,
                                               uint32_t head,
                                               double head_diameter,
                                               double head_depth,
                                               double head_angle,
                                               double middle_diameter,
                                               double end_diameter,
                                               double end_depth,
                                               double tip_angle,
                                               const char *designation,
                                               double thread_depth,
                                               uint32_t flags,
                                               double tolerance,
                                               struct CadaclysmBlacksmithSolid **out,
                                               uint32_t *roles_out,
                                               double *entries_out,
                                               double *thread_depths_out);

bool cadaclysm_blacksmith_assembly_hole_series(struct CadaclysmBlacksmithAssembly *assembly,
                                               const double *point,
                                               const double *direction,
                                               double start_diameter,
                                               uint32_t head,
                                               double head_diameter,
                                               double head_depth,
                                               double head_angle,
                                               double middle_diameter,
                                               double end_diameter,
                                               double end_depth,
                                               double tip_angle,
                                               const char *designation,
                                               double thread_depth,
                                               uint32_t flags,
                                               double tolerance,
                                               uint32_t *roles_out,
                                               double *entries_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_half_space(const struct CadaclysmBlacksmithSolid *solid,
                                                                 uint32_t face,
                                                                 const double *point,
                                                                 const struct CadaclysmBlacksmithSolid *reach,
                                                                 double tolerance);

uint32_t cadaclysm_blacksmith_solid_point_cloud(const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t count,
                                                double density,
                                                uint64_t seed,
                                                double tolerance,
                                                double *out);

uint32_t cadaclysm_blacksmith_solid_edge_deviations(const struct CadaclysmBlacksmithSolid *solid,
                                                    double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_wrap_curve(const struct CadaclysmBlacksmithSolid *solid,
                                                                      uint32_t face,
                                                                      const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                      uint32_t mode,
                                                                      const double *anchor,
                                                                      const double *plane,
                                                                      const double *direction,
                                                                      double tolerance,
                                                                      double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_wrap_profiles(const struct CadaclysmBlacksmithSolid *solid,
                                                                    uint32_t face,
                                                                    const struct CadaclysmBlacksmithProfile *const *profiles,
                                                                    uint32_t count,
                                                                    uint32_t mode,
                                                                    const double *anchor,
                                                                    const double *plane,
                                                                    const double *direction,
                                                                    double tolerance,
                                                                    double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_scribe(const struct CadaclysmBlacksmithSolid *solid,
                                                             uint32_t face,
                                                             const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                             uint32_t count,
                                                             uint32_t mode,
                                                             const double *anchor,
                                                             const double *plane,
                                                             const double *direction,
                                                             double tolerance,
                                                             double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_emboss(const struct CadaclysmBlacksmithSolid *solid,
                                                             uint32_t face,
                                                             const struct CadaclysmBlacksmithProfile *const *profiles,
                                                             uint32_t count,
                                                             double height,
                                                             double draft,
                                                             uint32_t mode,
                                                             const double *anchor,
                                                             const double *plane,
                                                             const double *direction,
                                                             double tolerance,
                                                             double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_emboss_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                                  uint32_t face,
                                                                  const struct CadaclysmBlacksmithProfile *const *profiles,
                                                                  uint32_t count,
                                                                  double height,
                                                                  double draft,
                                                                  uint32_t mode,
                                                                  const double *anchor,
                                                                  const double *plane,
                                                                  const double *direction,
                                                                  double tolerance,
                                                                  double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_indent(const struct CadaclysmBlacksmithSolid *target,
                                                             const struct CadaclysmBlacksmithSolid *tool,
                                                             double clearance,
                                                             double thickness,
                                                             const double *direction,
                                                             double tolerance,
                                                             double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_hole_stack(const struct CadaclysmBlacksmithSolid *solid,
                                                                 const double *points,
                                                                 uint32_t count,
                                                                 const double *direction,
                                                                 uint32_t extent,
                                                                 double depth,
                                                                 uint32_t face,
                                                                 double tip_angle,
                                                                 const double *near,
                                                                 uint32_t near_count,
                                                                 const double *far,
                                                                 uint32_t far_count,
                                                                 double tolerance,
                                                                 double *report_out,
                                                                 double *exits_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_hole_stack_tool(const struct CadaclysmBlacksmithSolid *solid,
                                                                      const double *points,
                                                                      uint32_t count,
                                                                      const double *direction,
                                                                      uint32_t extent,
                                                                      double depth,
                                                                      uint32_t face,
                                                                      double tip_angle,
                                                                      const double *near,
                                                                      uint32_t near_count,
                                                                      const double *far,
                                                                      uint32_t far_count,
                                                                      double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_from_mesh(const double *positions,
                                                                uint32_t vertex_count,
                                                                const uint32_t *indices,
                                                                uint32_t triangle_count,
                                                                double weld_tolerance,
                                                                double angle_tolerance,
                                                                double distance_tolerance,
                                                                uint32_t mode,
                                                                uint32_t *report);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_gear_involute(double module,
                                                                              uint32_t teeth,
                                                                              double pressure_angle,
                                                                              double shift,
                                                                              double addendum,
                                                                              double dedendum,
                                                                              double root_fillet,
                                                                              double backlash,
                                                                              double tolerance,
                                                                              struct CadaclysmBlacksmithGearReport *report_out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_gear_wheel_cycloidal(double module,
                                                                                     uint32_t teeth,
                                                                                     uint32_t pinion_leaves,
                                                                                     double thickness,
                                                                                     double addendum,
                                                                                     double dedendum,
                                                                                     double root_fillet,
                                                                                     double tolerance,
                                                                                     struct CadaclysmBlacksmithGearReport *report_out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_gear_pinion_cycloidal(double module,
                                                                                      uint32_t leaves,
                                                                                      uint32_t wheel_teeth,
                                                                                      double thickness,
                                                                                      uint32_t tip,
                                                                                      double clearance,
                                                                                      double root_fillet,
                                                                                      double tolerance,
                                                                                      struct CadaclysmBlacksmithGearReport *report_out);

double cadaclysm_blacksmith_gear_centre_distance_involute(double module,
                                                          uint32_t teeth_first,
                                                          uint32_t teeth_second,
                                                          double shift_first,
                                                          double shift_second,
                                                          double pressure_angle);

bool cadaclysm_blacksmith_naca_parse(const char *code, double *out);

uint32_t cadaclysm_blacksmith_naca_points(const double *airfoil,
                                          double chord,
                                          uint32_t count,
                                          bool closed_te,
                                          double *out);

uint32_t cadaclysm_blacksmith_naca_spline(const double *airfoil,
                                          double chord,
                                          uint32_t controls,
                                          bool closed_te,
                                          double *out,
                                          double *error_out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_naca(const double *airfoil,
                                                                     double chord,
                                                                     bool closed_te,
                                                                     double tolerance,
                                                                     double *error_out);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_twist(const double *start,
                                                                  const double *end,
                                                                  double angle,
                                                                  bool infinite);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_bend(const double *start,
                                                                 const double *end,
                                                                 const double *point,
                                                                 double angle,
                                                                 bool straight,
                                                                 bool symmetric);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_taper(const double *start,
                                                                  const double *end,
                                                                  double start_radius,
                                                                  double end_radius,
                                                                  const double *flat,
                                                                  bool infinite);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_stretch(const double *start,
                                                                    const double *end,
                                                                    double new_length);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_flow(const struct CadaclysmBlacksmithNurbsCurve *from,
                                                                 const struct CadaclysmBlacksmithNurbsCurve *to,
                                                                 bool prevent_stretching);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_splop(const double *plane,
                                                                  const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                  double u,
                                                                  double v,
                                                                  double scale,
                                                                  double angle);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_sporph(const struct CadaclysmBlacksmithNurbsSurface *from,
                                                                   const struct CadaclysmBlacksmithNurbsSurface *to);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_maelstrom(const double *plane,
                                                                      double radius0,
                                                                      double radius1,
                                                                      double angle);

struct CadaclysmBlacksmithMorph *cadaclysm_blacksmith_morph_with_options(const struct CadaclysmBlacksmithMorph *morph,
                                                                         double tolerance,
                                                                         bool quick_preview,
                                                                         bool preserve_structure);

const char *cadaclysm_blacksmith_morph_kind(const struct CadaclysmBlacksmithMorph *morph);

bool cadaclysm_blacksmith_morph_points(const struct CadaclysmBlacksmithMorph *morph,
                                       const double *xyz,
                                       size_t count,
                                       double *out);

uint32_t cadaclysm_blacksmith_morph_mesh(const struct CadaclysmBlacksmithMorph *morph,
                                         const double *positions,
                                         size_t position_count,
                                         const uint32_t *indices,
                                         size_t index_count,
                                         double *out);

uint32_t cadaclysm_blacksmith_morph_mesh_indices(const struct CadaclysmBlacksmithMorph *morph,
                                                 const double *positions,
                                                 size_t position_count,
                                                 const uint32_t *indices,
                                                 size_t index_count,
                                                 uint32_t *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_morph_curve(const struct CadaclysmBlacksmithMorph *morph,
                                                                       const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                       double *deviation_out);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_morph_surface(const struct CadaclysmBlacksmithMorph *morph,
                                                                           const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                           double *deviation_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_morph_solid(const struct CadaclysmBlacksmithMorph *morph,
                                                                  const struct CadaclysmBlacksmithSolid *solid,
                                                                  double *deviation_out);

void cadaclysm_blacksmith_morph_free(struct CadaclysmBlacksmithMorph *morph);

bool cadaclysm_blacksmith_contact_settle(const struct CadaclysmBlacksmithProfile *driver,
                                         double driver_pivot_x,
                                         double driver_pivot_y,
                                         double driver_angle,
                                         const struct CadaclysmBlacksmithProfile *follower,
                                         double follower_pivot_x,
                                         double follower_pivot_y,
                                         double previous,
                                         int32_t direction,
                                         double limit,
                                         double tolerance,
                                         struct CadaclysmBlacksmithSettle *out);

struct CadaclysmBlacksmithSweptClashes *cadaclysm_blacksmith_collider_swept_clash(struct CadaclysmBlacksmithCollider *collider,
                                                                                  const double *poses,
                                                                                  uint32_t pose_count,
                                                                                  uint32_t frame_count,
                                                                                  double clearance,
                                                                                  double resolution,
                                                                                  uint32_t max_steps,
                                                                                  uint32_t share_k,
                                                                                  uint32_t share_n);

struct CadaclysmBlacksmithSweptClashes *cadaclysm_blacksmith_swept_clash(const struct CadaclysmBlacksmithSolid *const *a,
                                                                         uint32_t a_count,
                                                                         const double *poses_a,
                                                                         const struct CadaclysmBlacksmithSolid *const *b,
                                                                         uint32_t b_count,
                                                                         const double *poses_b,
                                                                         uint32_t pose_count,
                                                                         double tolerance,
                                                                         double clearance,
                                                                         double resolution,
                                                                         uint32_t max_steps,
                                                                         const uint32_t *allowed,
                                                                         uint32_t allowed_count);

void cadaclysm_blacksmith_swept_clashes_free(struct CadaclysmBlacksmithSweptClashes *swept);

uint32_t cadaclysm_blacksmith_swept_clashes_count(const struct CadaclysmBlacksmithSweptClashes *swept);

bool cadaclysm_blacksmith_swept_clashes_at(const struct CadaclysmBlacksmithSweptClashes *swept,
                                           uint32_t i,
                                           struct CadaclysmBlacksmithSweptClash *out);

bool cadaclysm_blacksmith_swept_clashes_interval(const struct CadaclysmBlacksmithSweptClashes *swept,
                                                 uint32_t i,
                                                 uint32_t k,
                                                 double *out);

struct CadaclysmBlacksmithClashes *cadaclysm_blacksmith_swept_clashes_firsts(const struct CadaclysmBlacksmithSweptClashes *swept);

struct CadaclysmBlacksmithClassifier *cadaclysm_blacksmith_classifier_new(const struct CadaclysmBlacksmithSolid *solid,
                                                                          double tolerance);

bool cadaclysm_blacksmith_classifier_contains(const struct CadaclysmBlacksmithClassifier *classifier,
                                              const double *point,
                                              uint32_t *out);

void cadaclysm_blacksmith_classifier_free(struct CadaclysmBlacksmithClassifier *classifier);

bool cadaclysm_blacksmith_contains(const struct CadaclysmBlacksmithSolid *solid,
                                   const double *point,
                                   double tolerance,
                                   uint32_t *out);

bool cadaclysm_blacksmith_solid_bounds_box(const struct CadaclysmBlacksmithSolid *solid,
                                           double tolerance,
                                           struct CadaclysmBlacksmithBox *out);

bool cadaclysm_blacksmith_box_moved(const struct CadaclysmBlacksmithBox *box_,
                                    const double *frame,
                                    struct CadaclysmBlacksmithBox *out);

bool cadaclysm_blacksmith_box_overlaps(const struct CadaclysmBlacksmithBox *a,
                                       const struct CadaclysmBlacksmithBox *b);

bool cadaclysm_blacksmith_boxes_apart(const struct CadaclysmBlacksmithBox *a,
                                      const double *frame_a,
                                      const struct CadaclysmBlacksmithBox *b,
                                      const double *frame_b,
                                      bool *apart);

struct CadaclysmBlacksmithCollider *cadaclysm_blacksmith_collider_new(const struct CadaclysmBlacksmithSolid *const *solids,
                                                                      uint32_t count,
                                                                      double tolerance,
                                                                      const uint32_t *groups,
                                                                      const uint32_t *allowed,
                                                                      uint32_t allowed_count);

void cadaclysm_blacksmith_collider_free(struct CadaclysmBlacksmithCollider *collider);

uint32_t cadaclysm_blacksmith_collider_group_count(const struct CadaclysmBlacksmithCollider *collider);

bool cadaclysm_blacksmith_collider_stats(const struct CadaclysmBlacksmithCollider *collider,
                                         struct CadaclysmBlacksmithColliderStats *out);

struct CadaclysmBlacksmithCollisions *cadaclysm_blacksmith_collider_check(struct CadaclysmBlacksmithCollider *collider,
                                                                          const double *frames,
                                                                          uint32_t frame_count,
                                                                          uint32_t share_k,
                                                                          uint32_t share_n);

void cadaclysm_blacksmith_collisions_free(struct CadaclysmBlacksmithCollisions *collisions);

uint32_t cadaclysm_blacksmith_collisions_count(const struct CadaclysmBlacksmithCollisions *collisions);

bool cadaclysm_blacksmith_collisions_hit(const struct CadaclysmBlacksmithCollisions *collisions,
                                         uint32_t i,
                                         struct CadaclysmBlacksmithCollisionHit *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_collisions_solid(const struct CadaclysmBlacksmithCollisions *collisions,
                                                                       uint32_t i);

struct CadaclysmBlacksmithDocument *cadaclysm_blacksmith_document_new(const char *units);

struct CadaclysmBlacksmithDocument *cadaclysm_blacksmith_document_load(const char *text);

char *cadaclysm_blacksmith_document_save(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_apply(struct CadaclysmBlacksmithDocument *doc,
                                          const char *op,
                                          const char *message);

char *cadaclysm_blacksmith_document_preview(struct CadaclysmBlacksmithDocument *doc,
                                            const char *op);

bool cadaclysm_blacksmith_document_preview_begin(struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_end_preview(struct CadaclysmBlacksmithDocument *doc);

bool cadaclysm_blacksmith_document_batch_begin(struct CadaclysmBlacksmithDocument *doc,
                                               const char *message);

char *cadaclysm_blacksmith_document_batch_end(struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_batch_abort(struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_undo(struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_redo(struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_params(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_evaluate(struct CadaclysmBlacksmithDocument *doc,
                                             bool cheap_only);

char *cadaclysm_blacksmith_document_evaluate_with(struct CadaclysmBlacksmithDocument *doc,
                                                  bool cheap_only,
                                                  CadaclysmBlacksmithDocumentProgress progress,
                                                  void *user);

char *cadaclysm_blacksmith_document_result_kind(const struct CadaclysmBlacksmithDocument *doc,
                                                const char *id);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_document_result_solid(const struct CadaclysmBlacksmithDocument *doc,
                                                                            const char *id);

struct CadaclysmBlacksmithGarment *cadaclysm_blacksmith_document_result_garment(const struct CadaclysmBlacksmithDocument *doc,
                                                                                const char *id);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_document_result_profile(const struct CadaclysmBlacksmithDocument *doc,
                                                                                const char *id);

uint32_t cadaclysm_blacksmith_document_result_profile_count(const struct CadaclysmBlacksmithDocument *doc,
                                                            const char *id);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_document_result_profile_at(const struct CadaclysmBlacksmithDocument *doc,
                                                                                   const char *id,
                                                                                   uint32_t i);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_document_result_nurbs_curve(const struct CadaclysmBlacksmithDocument *doc,
                                                                                       const char *id);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_document_result_subd(const struct CadaclysmBlacksmithDocument *doc,
                                                                          const char *id);

char *cadaclysm_blacksmith_document_value(const struct CadaclysmBlacksmithDocument *doc,
                                          const char *id);

char *cadaclysm_blacksmith_document_table_csv(const struct CadaclysmBlacksmithDocument *doc,
                                              const char *id);

char *cadaclysm_blacksmith_document_eval(const struct CadaclysmBlacksmithDocument *doc,
                                         const char *text,
                                         const char *params);

char *cadaclysm_blacksmith_document_errors(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_kinds(void);

char *cadaclysm_blacksmith_document_solid_body(const struct CadaclysmBlacksmithSolid *solid);

char *cadaclysm_blacksmith_document_profile_path(const struct CadaclysmBlacksmithProfile *profile);

char *cadaclysm_blacksmith_document_branch_new(struct CadaclysmBlacksmithDocument *doc,
                                               const char *name,
                                               const char *at);

char *cadaclysm_blacksmith_document_branch_switch(struct CadaclysmBlacksmithDocument *doc,
                                                  const char *name_or_commit_id);

char *cadaclysm_blacksmith_document_tips(const struct CadaclysmBlacksmithDocument *doc);

bool cadaclysm_blacksmith_document_branch_rename(struct CadaclysmBlacksmithDocument *doc,
                                                 const char *old,
                                                 const char *new_);

bool cadaclysm_blacksmith_document_branch_delete(struct CadaclysmBlacksmithDocument *doc,
                                                 const char *name);

char *cadaclysm_blacksmith_document_branch_list(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_log(const struct CadaclysmBlacksmithDocument *doc,
                                        const char *branch);

uint64_t cadaclysm_blacksmith_document_revision(const struct CadaclysmBlacksmithDocument *doc);

int64_t cadaclysm_blacksmith_document_rollback(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_materials(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_tree(const struct CadaclysmBlacksmithDocument *doc);

bool cadaclysm_blacksmith_document_clear_history(struct CadaclysmBlacksmithDocument *doc);

bool cadaclysm_blacksmith_document_set_author(struct CadaclysmBlacksmithDocument *doc,
                                              const char *author);

char *cadaclysm_blacksmith_document_save_state(const struct CadaclysmBlacksmithDocument *doc);

bool cadaclysm_blacksmith_document_provide_blob(struct CadaclysmBlacksmithDocument *doc,
                                                const char *hash,
                                                const char *text);

char *cadaclysm_blacksmith_document_missing_blobs(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_head(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_nodes(const struct CadaclysmBlacksmithDocument *doc,
                                          const char *ids);

char *cadaclysm_blacksmith_document_inputs(const struct CadaclysmBlacksmithDocument *doc,
                                           const char *id,
                                           bool transitive);

char *cadaclysm_blacksmith_document_readers(const struct CadaclysmBlacksmithDocument *doc,
                                            const char *id,
                                            bool transitive);

char *cadaclysm_blacksmith_document_probe(struct CadaclysmBlacksmithDocument *doc,
                                          const char *op,
                                          const char *ids);

void cadaclysm_blacksmith_document_probe_end(struct CadaclysmBlacksmithDocument *doc);

uint32_t cadaclysm_blacksmith_document_result_bezier_count(const struct CadaclysmBlacksmithDocument *doc,
                                                           const char *id);

bool cadaclysm_blacksmith_document_result_beziers(const struct CadaclysmBlacksmithDocument *doc,
                                                  const char *id,
                                                  const double *frame,
                                                  double *out);

char *cadaclysm_blacksmith_document_meta(const struct CadaclysmBlacksmithDocument *doc,
                                         const char *app);

char *cadaclysm_blacksmith_document_configurations(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_interfaces(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_resolved(const struct CadaclysmBlacksmithDocument *doc,
                                             const char *path);

char *cadaclysm_blacksmith_document_configuration(const struct CadaclysmBlacksmithDocument *doc);

char *cadaclysm_blacksmith_document_check_links(const struct CadaclysmBlacksmithDocument *doc,
                                                const char *base_dir);

char *cadaclysm_blacksmith_document_update_links(struct CadaclysmBlacksmithDocument *doc,
                                                 const char *base_dir,
                                                 const char *name,
                                                 bool auto_only,
                                                 const char *message);

char *cadaclysm_blacksmith_document_update_links_deep(struct CadaclysmBlacksmithDocument *doc,
                                                      const char *base_dir,
                                                      const char *name,
                                                      bool auto_only,
                                                      bool deep,
                                                      const char *message);

char *cadaclysm_blacksmith_document_check_links_from(const struct CadaclysmBlacksmithDocument *doc,
                                                     const char *sources);

char *cadaclysm_blacksmith_document_update_links_from(struct CadaclysmBlacksmithDocument *doc,
                                                      const char *sources,
                                                      const char *name,
                                                      bool auto_only,
                                                      const char *message);

char *cadaclysm_blacksmith_document_update_links_deep_from(struct CadaclysmBlacksmithDocument *doc,
                                                           const char *sources,
                                                           const char *name,
                                                           bool auto_only,
                                                           bool deep,
                                                           const char *message);

char *cadaclysm_blacksmith_document_feature(struct CadaclysmBlacksmithDocument *doc,
                                            const char *id);

char *cadaclysm_blacksmith_document_owners(struct CadaclysmBlacksmithDocument *doc, const char *id);

char *cadaclysm_blacksmith_document_definition(const struct CadaclysmBlacksmithDocument *doc,
                                               const char *id);

char *cadaclysm_blacksmith_document_set_definition(struct CadaclysmBlacksmithDocument *doc,
                                                   const char *id,
                                                   const char *args,
                                                   const char *message);

void cadaclysm_blacksmith_document_free(struct CadaclysmBlacksmithDocument *doc);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_draft(const struct CadaclysmBlacksmithSolid *solid,
                                                            const uint32_t *faces,
                                                            size_t count,
                                                            const double *plane,
                                                            double angle,
                                                            double tolerance,
                                                            CadaclysmBlacksmithProgress progress,
                                                            void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_draft_two_sided(const struct CadaclysmBlacksmithSolid *solid,
                                                                      const uint32_t *faces,
                                                                      size_t count,
                                                                      const double *plane,
                                                                      double above,
                                                                      double below,
                                                                      double tolerance,
                                                                      CadaclysmBlacksmithProgress progress,
                                                                      void *user);

bool cadaclysm_blacksmith_draft_angle_at(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t face,
                                         const double *point,
                                         const double *pull,
                                         struct CadaclysmBlacksmithDraftPoint *out);

struct CadaclysmBlacksmithDraftAnalysis *cadaclysm_blacksmith_draft_analysis(const struct CadaclysmBlacksmithSolid *solid,
                                                                             const double *pull,
                                                                             double threshold,
                                                                             double tolerance);

uint32_t cadaclysm_blacksmith_draft_analysis_count(const struct CadaclysmBlacksmithDraftAnalysis *analysis);

bool cadaclysm_blacksmith_draft_analysis_face(const struct CadaclysmBlacksmithDraftAnalysis *analysis,
                                              uint32_t i,
                                              struct CadaclysmBlacksmithFaceDraft *out);

void cadaclysm_blacksmith_draft_analysis_free(struct CadaclysmBlacksmithDraftAnalysis *analysis);

struct CadaclysmBlacksmithDocument *cadaclysm_bim_document_new(const char *units);

struct CadaclysmBlacksmithDocument *cadaclysm_bim_document_load(const char *text);

char *cadaclysm_bim_kinds(void);

char *cadaclysm_bim_document_export_ifc(struct CadaclysmBlacksmithDocument *doc,
                                        const char *options_json);

char *cadaclysm_bim_sheet_svg(struct CadaclysmBlacksmithDocument *doc,
                              const char *id);

uint8_t *cadaclysm_bim_sheet_pdf(struct CadaclysmBlacksmithDocument *doc,
                                 const char *id,
                                 size_t *len);

uint8_t *cadaclysm_bim_sheets_pdf(struct CadaclysmBlacksmithDocument *doc,
                                  const char *ids_json,
                                  size_t *len);

bool cadaclysm_parts_catalog_load(const char *dir);

struct CadaclysmBlacksmithDocument *cadaclysm_parts_document_new(void);

struct CadaclysmBlacksmithDocument *cadaclysm_parts_document_load(const char *text);

char *cadaclysm_parts_kinds(void);

struct CadaclysmBlacksmithCloth *cadaclysm_blacksmith_cloth_new(const struct CadaclysmBlacksmithGarment *g,
                                                                const double *avatar_positions,
                                                                size_t position_count,
                                                                const uint32_t *avatar_indices,
                                                                size_t index_count,
                                                                const double *options);

struct CadaclysmBlacksmithCloth *cadaclysm_blacksmith_cloth_new_stl(const struct CadaclysmBlacksmithGarment *g,
                                                                    const uint8_t *stl,
                                                                    size_t len,
                                                                    const double *options);

void cadaclysm_blacksmith_cloth_free(struct CadaclysmBlacksmithCloth *c);

bool cadaclysm_blacksmith_cloth_default_options(double *out);

bool cadaclysm_blacksmith_cloth_options(const struct CadaclysmBlacksmithCloth *c, double *out);

bool cadaclysm_blacksmith_cloth_set_options(struct CadaclysmBlacksmithCloth *c,
                                            const double *options);

bool cadaclysm_blacksmith_cloth_step(struct CadaclysmBlacksmithCloth *c, uint32_t frames);

bool cadaclysm_blacksmith_cloth_status(const struct CadaclysmBlacksmithCloth *c, double *out);

const float *cadaclysm_blacksmith_cloth_positions(struct CadaclysmBlacksmithCloth *c,
                                                  size_t *count);

const uint32_t *cadaclysm_blacksmith_cloth_triangles(struct CadaclysmBlacksmithCloth *c,
                                                     size_t *count);

const float *cadaclysm_blacksmith_cloth_rest(struct CadaclysmBlacksmithCloth *c, size_t *count);

const uint32_t *cadaclysm_blacksmith_cloth_vertex_patterns(struct CadaclysmBlacksmithCloth *c,
                                                           size_t *count);

const double *cadaclysm_blacksmith_cloth_vertex_links(struct CadaclysmBlacksmithCloth *c,
                                                      size_t *count);

bool cadaclysm_blacksmith_cloth_vertex_link(const struct CadaclysmBlacksmithCloth *c,
                                            uint32_t vertex,
                                            double *out);

const double *cadaclysm_blacksmith_cloth_strain(struct CadaclysmBlacksmithCloth *c,
                                                uint32_t map,
                                                const double *positions,
                                                size_t position_count,
                                                size_t *count);

const double *cadaclysm_blacksmith_cloth_strain_colours(struct CadaclysmBlacksmithCloth *c,
                                                        uint32_t map,
                                                        double lo,
                                                        double hi,
                                                        const double *positions,
                                                        size_t position_count,
                                                        size_t *count);

uint32_t cadaclysm_blacksmith_cloth_tape_path(const double *positions,
                                              size_t position_count,
                                              const uint32_t *indices,
                                              size_t index_count,
                                              const double *points,
                                              size_t point_count,
                                              bool closed,
                                              double *out);

uint32_t cadaclysm_blacksmith_cloth_tape_girth(const double *positions,
                                               size_t position_count,
                                               const uint32_t *indices,
                                               size_t index_count,
                                               const double *point,
                                               const double *normal,
                                               bool hull,
                                               double *out);

bool cadaclysm_blacksmith_cloth_pin(struct CadaclysmBlacksmithCloth *c,
                                    uint32_t vertex,
                                    const double *at);

bool cadaclysm_blacksmith_cloth_unpin(struct CadaclysmBlacksmithCloth *c, uint32_t vertex);

bool cadaclysm_blacksmith_cloth_drag(struct CadaclysmBlacksmithCloth *c,
                                     uint32_t vertex,
                                     const double *target);

bool cadaclysm_blacksmith_cloth_freeze(struct CadaclysmBlacksmithCloth *c,
                                       uint32_t pattern,
                                       bool on);

bool cadaclysm_blacksmith_cloth_is_frozen(const struct CadaclysmBlacksmithCloth *c,
                                          uint32_t pattern);

uint32_t cadaclysm_blacksmith_cloth_tack_pairs(const struct CadaclysmBlacksmithCloth *c);

uint32_t cadaclysm_blacksmith_cloth_welded_tacks(const struct CadaclysmBlacksmithCloth *c);

bool cadaclysm_blacksmith_cloth_set_trims(struct CadaclysmBlacksmithCloth *c,
                                          const double *placements,
                                          size_t placement_count,
                                          const double *templates,
                                          size_t template_count);

uint32_t cadaclysm_blacksmith_cloth_trim_vertex_count(const struct CadaclysmBlacksmithCloth *c);

const float *cadaclysm_blacksmith_cloth_trim_vertices(struct CadaclysmBlacksmithCloth *c,
                                                      size_t *count);

const uint32_t *cadaclysm_blacksmith_cloth_trim_indices(struct CadaclysmBlacksmithCloth *c,
                                                        size_t *count);

bool cadaclysm_blacksmith_cloth_remesh_pattern(struct CadaclysmBlacksmithCloth *c,
                                               const struct CadaclysmBlacksmithGarment *g,
                                               uint32_t pattern);

bool cadaclysm_blacksmith_cloth_remesh_pattern_trims(struct CadaclysmBlacksmithCloth *c,
                                                     const struct CadaclysmBlacksmithGarment *g,
                                                     uint32_t pattern,
                                                     const double *placements,
                                                     size_t placement_count,
                                                     const double *templates,
                                                     size_t template_count);

const uint32_t *cadaclysm_blacksmith_cloth_skipped_trims(struct CadaclysmBlacksmithCloth *c,
                                                         size_t *count);

char *cadaclysm_blacksmith_cloth_skipped_trim_reason(const struct CadaclysmBlacksmithCloth *c,
                                                     uint32_t i);

void cadaclysm_blacksmith_fem_options_init(struct CadaclysmBlacksmithFemOptions *options);

struct CadaclysmBlacksmithFemMesh *cadaclysm_blacksmith_fem_mesh(const struct CadaclysmBlacksmithSolid *solid,
                                                                 const double *placement,
                                                                 const struct CadaclysmBlacksmithFemOptions *options,
                                                                 CadaclysmBlacksmithProgress progress,
                                                                 void *user);

void cadaclysm_blacksmith_fem_mesh_free(struct CadaclysmBlacksmithFemMesh *m);

bool cadaclysm_blacksmith_fem_mesh_view(const struct CadaclysmBlacksmithFemMesh *m,
                                        struct CadaclysmBlacksmithFemMeshView *out);

bool cadaclysm_blacksmith_fem_mesh_edge(const struct CadaclysmBlacksmithFemMesh *m,
                                        uint32_t i,
                                        struct CadaclysmBlacksmithFemEdge *out);

bool cadaclysm_blacksmith_fem_mesh_vertex(const struct CadaclysmBlacksmithFemMesh *m,
                                          uint32_t i,
                                          struct CadaclysmBlacksmithFemVertex *out);

bool cadaclysm_blacksmith_fem_mesh_open_edge(const struct CadaclysmBlacksmithFemMesh *m,
                                             uint32_t i,
                                             uint32_t *a,
                                             uint32_t *b,
                                             uint32_t *brep_edge);

bool cadaclysm_blacksmith_fem_mesh_folded_edge(const struct CadaclysmBlacksmithFemMesh *m,
                                               uint32_t i,
                                               uint32_t *a,
                                               uint32_t *b,
                                               uint32_t *brep_edge);

uint32_t cadaclysm_blacksmith_fem_mesh_crossing_count(const struct CadaclysmBlacksmithFemMesh *m);

bool cadaclysm_blacksmith_fem_mesh_crossing(const struct CadaclysmBlacksmithFemMesh *m,
                                            uint32_t i,
                                            uint32_t *a,
                                            uint32_t *b);

char *cadaclysm_blacksmith_fem_mesh_msh_text(const struct CadaclysmBlacksmithFemMesh *m);

bool cadaclysm_blacksmith_fem_mesh_save_msh(const struct CadaclysmBlacksmithFemMesh *m,
                                            const char *path);

struct CadaclysmBlacksmithGarment *cadaclysm_blacksmith_garment_new(void);

void cadaclysm_blacksmith_garment_free(struct CadaclysmBlacksmithGarment *g);

uint32_t cadaclysm_blacksmith_garment_add_fabric(struct CadaclysmBlacksmithGarment *g,
                                                 const char *name,
                                                 const double *params);

bool cadaclysm_blacksmith_garment_fabric_params(const struct CadaclysmBlacksmithGarment *g,
                                                uint32_t id,
                                                double *out);

char *cadaclysm_blacksmith_garment_fabric_name(const struct CadaclysmBlacksmithGarment *g,
                                               uint32_t id);

uint32_t cadaclysm_blacksmith_garment_add_pattern(struct CadaclysmBlacksmithGarment *g,
                                                  const char *name,
                                                  const struct CadaclysmBlacksmithProfile *outline,
                                                  double grain_x,
                                                  double grain_y,
                                                  uint32_t fabric,
                                                  int32_t layer,
                                                  const double *allowance,
                                                  size_t count);

char *cadaclysm_blacksmith_garment_pattern_name(const struct CadaclysmBlacksmithGarment *g,
                                                uint32_t id);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_garment_pattern_outline(const struct CadaclysmBlacksmithGarment *g,
                                                                                uint32_t id);

bool cadaclysm_blacksmith_garment_pattern_info(const struct CadaclysmBlacksmithGarment *g,
                                               uint32_t id,
                                               double *out);

const double *cadaclysm_blacksmith_garment_pattern_allowance(struct CadaclysmBlacksmithGarment *g,
                                                             uint32_t id,
                                                             size_t *count);

bool cadaclysm_blacksmith_garment_pattern_set_frame(struct CadaclysmBlacksmithGarment *g,
                                                    uint32_t id,
                                                    const double *frame);

bool cadaclysm_blacksmith_garment_pattern_frame(const struct CadaclysmBlacksmithGarment *g,
                                                uint32_t id,
                                                double *out);

bool cadaclysm_blacksmith_garment_pattern_set_wrap(struct CadaclysmBlacksmithGarment *g,
                                                   uint32_t id,
                                                   const double *wrap);

bool cadaclysm_blacksmith_garment_pattern_add_notch(struct CadaclysmBlacksmithGarment *g,
                                                    uint32_t id,
                                                    double at,
                                                    uint32_t kind,
                                                    double depth);

const double *cadaclysm_blacksmith_garment_pattern_notches(struct CadaclysmBlacksmithGarment *g,
                                                           uint32_t id,
                                                           size_t *count);

const double *cadaclysm_blacksmith_garment_pattern_notch_lines(struct CadaclysmBlacksmithGarment *g,
                                                               uint32_t id,
                                                               double tolerance,
                                                               size_t *count);

bool cadaclysm_blacksmith_garment_pattern_add_internal(struct CadaclysmBlacksmithGarment *g,
                                                       uint32_t id,
                                                       uint32_t kind,
                                                       const struct CadaclysmBlacksmithProfile *path);

uint32_t cadaclysm_blacksmith_garment_pattern_internal_count(const struct CadaclysmBlacksmithGarment *g,
                                                             uint32_t id);

uint32_t cadaclysm_blacksmith_garment_pattern_internal_kind(const struct CadaclysmBlacksmithGarment *g,
                                                            uint32_t id,
                                                            uint32_t i);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_garment_pattern_internal(const struct CadaclysmBlacksmithGarment *g,
                                                                                 uint32_t id,
                                                                                 uint32_t i);

uint32_t cadaclysm_blacksmith_garment_add_seam(struct CadaclysmBlacksmithGarment *g,
                                               uint32_t pa,
                                               double a_from,
                                               double a_to,
                                               uint32_t pb,
                                               double b_from,
                                               double b_to,
                                               bool reversed);

uint32_t cadaclysm_blacksmith_garment_add_seam_loops(struct CadaclysmBlacksmithGarment *g,
                                                     uint32_t pa,
                                                     double a_from,
                                                     double a_to,
                                                     uint32_t a_loop,
                                                     uint32_t pb,
                                                     double b_from,
                                                     double b_to,
                                                     uint32_t b_loop,
                                                     bool reversed);

bool cadaclysm_blacksmith_garment_seam(const struct CadaclysmBlacksmithGarment *g,
                                       uint32_t id,
                                       double *out);

bool cadaclysm_blacksmith_garment_remove_pattern(struct CadaclysmBlacksmithGarment *g, uint32_t id);

bool cadaclysm_blacksmith_garment_remove_seam(struct CadaclysmBlacksmithGarment *g, uint32_t id);

const uint32_t *cadaclysm_blacksmith_garment_patterns(struct CadaclysmBlacksmithGarment *g,
                                                      size_t *count);

const uint32_t *cadaclysm_blacksmith_garment_seams(struct CadaclysmBlacksmithGarment *g,
                                                   size_t *count);

const uint32_t *cadaclysm_blacksmith_garment_fabrics(struct CadaclysmBlacksmithGarment *g,
                                                     size_t *count);

uint32_t cadaclysm_blacksmith_garment_validate(struct CadaclysmBlacksmithGarment *g,
                                               double accuracy);

bool cadaclysm_blacksmith_garment_issue(const struct CadaclysmBlacksmithGarment *g,
                                        uint32_t i,
                                        double *out);

char *cadaclysm_blacksmith_garment_issue_message(const struct CadaclysmBlacksmithGarment *g,
                                                 uint32_t i);

bool cadaclysm_blacksmith_garment_set_piece_sim(struct CadaclysmBlacksmithGarment *g,
                                                uint32_t pattern,
                                                bool frozen,
                                                double strengthen,
                                                double pressure);

bool cadaclysm_blacksmith_garment_piece_sim(const struct CadaclysmBlacksmithGarment *g,
                                            uint32_t pattern,
                                            double *out);

bool cadaclysm_blacksmith_garment_set_shrinkage(struct CadaclysmBlacksmithGarment *g,
                                                uint32_t fabric,
                                                double warp,
                                                double weft);

bool cadaclysm_blacksmith_garment_shrinkage(const struct CadaclysmBlacksmithGarment *g,
                                            uint32_t fabric,
                                            double *out);

bool cadaclysm_blacksmith_garment_set_fold(struct CadaclysmBlacksmithGarment *g,
                                           uint32_t pattern,
                                           uint32_t index,
                                           double angle,
                                           double strength);

bool cadaclysm_blacksmith_garment_fold(const struct CadaclysmBlacksmithGarment *g,
                                       uint32_t pattern,
                                       uint32_t index,
                                       double *out);

uint32_t cadaclysm_blacksmith_garment_add_tack(struct CadaclysmBlacksmithGarment *g,
                                               uint32_t pa,
                                               double ua,
                                               double va,
                                               uint32_t pb,
                                               double ub,
                                               double vb);

bool cadaclysm_blacksmith_garment_remove_tack(struct CadaclysmBlacksmithGarment *g, uint32_t id);

const double *cadaclysm_blacksmith_garment_tacks(struct CadaclysmBlacksmithGarment *g,
                                                 size_t *count);

uint32_t cadaclysm_blacksmith_garment_add_elastic_internal(struct CadaclysmBlacksmithGarment *g,
                                                           uint32_t pattern,
                                                           uint32_t index,
                                                           double ratio,
                                                           double stiffness);

uint32_t cadaclysm_blacksmith_garment_add_elastic_outline(struct CadaclysmBlacksmithGarment *g,
                                                          uint32_t pattern,
                                                          double from,
                                                          double to,
                                                          double ratio,
                                                          double stiffness);

bool cadaclysm_blacksmith_garment_remove_elastic(struct CadaclysmBlacksmithGarment *g, uint32_t id);

const double *cadaclysm_blacksmith_garment_elastics(struct CadaclysmBlacksmithGarment *g,
                                                    size_t *count);

bool cadaclysm_blacksmith_garment_set_seam_strength(struct CadaclysmBlacksmithGarment *g,
                                                    uint32_t seam,
                                                    double strength);

double cadaclysm_blacksmith_garment_seam_strength(const struct CadaclysmBlacksmithGarment *g,
                                                  uint32_t seam);

bool cadaclysm_blacksmith_garment_set_pins(struct CadaclysmBlacksmithGarment *g,
                                           const double *pins,
                                           size_t count);

const double *cadaclysm_blacksmith_garment_pins(struct CadaclysmBlacksmithGarment *g,
                                                size_t *count);

bool cadaclysm_blacksmith_garment_set_sim_options(struct CadaclysmBlacksmithGarment *g,
                                                  const double *options);

bool cadaclysm_blacksmith_garment_sim_options(const struct CadaclysmBlacksmithGarment *g,
                                              double *out);

uint32_t cadaclysm_blacksmith_garment_close_dart_cut(struct CadaclysmBlacksmithGarment *g,
                                                     uint32_t pattern,
                                                     uint32_t internal,
                                                     double accuracy);

uint32_t cadaclysm_blacksmith_garment_close_dart_folded(struct CadaclysmBlacksmithGarment *g,
                                                        uint32_t pattern,
                                                        uint32_t internal,
                                                        double accuracy);

bool cadaclysm_blacksmith_garment_rotate_dart(struct CadaclysmBlacksmithGarment *g,
                                              uint32_t pattern,
                                              uint32_t internal,
                                              double to,
                                              double accuracy);

uint32_t cadaclysm_blacksmith_garment_add_pleats(struct CadaclysmBlacksmithGarment *g,
                                                 uint32_t pattern,
                                                 double lx0,
                                                 double ly0,
                                                 double lx1,
                                                 double ly1,
                                                 double ax0,
                                                 double ay0,
                                                 double ax1,
                                                 double ay1,
                                                 uint32_t count,
                                                 double depth,
                                                 uint32_t kind,
                                                 uint32_t direction,
                                                 bool top_tack,
                                                 double accuracy);

bool cadaclysm_blacksmith_garment_remove_pleats(struct CadaclysmBlacksmithGarment *g,
                                                uint32_t group);

const double *cadaclysm_blacksmith_garment_pleats(struct CadaclysmBlacksmithGarment *g,
                                                  size_t *count);

bool cadaclysm_blacksmith_garment_set_fold_prefold(struct CadaclysmBlacksmithGarment *g,
                                                   uint32_t pattern,
                                                   uint32_t index,
                                                   bool on);

bool cadaclysm_blacksmith_garment_fold_prefold(const struct CadaclysmBlacksmithGarment *g,
                                               uint32_t pattern,
                                               uint32_t index);

uint32_t cadaclysm_blacksmith_garment_add_topstitch_outline(struct CadaclysmBlacksmithGarment *g,
                                                            uint32_t pattern,
                                                            double from,
                                                            double to,
                                                            uint32_t loop_index,
                                                            double offset,
                                                            double stitch_length,
                                                            double thread,
                                                            uint32_t rows,
                                                            double gap,
                                                            double red,
                                                            double green,
                                                            double blue,
                                                            double accuracy);

uint32_t cadaclysm_blacksmith_garment_add_topstitch_internal(struct CadaclysmBlacksmithGarment *g,
                                                             uint32_t pattern,
                                                             uint32_t index,
                                                             double stitch_length,
                                                             double thread,
                                                             uint32_t rows,
                                                             double gap,
                                                             double red,
                                                             double green,
                                                             double blue,
                                                             double accuracy);

uint32_t cadaclysm_blacksmith_garment_add_button(struct CadaclysmBlacksmithGarment *g,
                                                 uint32_t pattern,
                                                 double x,
                                                 double y,
                                                 double diameter,
                                                 double thickness,
                                                 uint32_t holes,
                                                 double red,
                                                 double green,
                                                 double blue,
                                                 double mass,
                                                 double accuracy);

uint32_t cadaclysm_blacksmith_garment_add_buttonhole(struct CadaclysmBlacksmithGarment *g,
                                                     uint32_t pattern,
                                                     double x,
                                                     double y,
                                                     double angle,
                                                     double length,
                                                     double red,
                                                     double green,
                                                     double blue,
                                                     double accuracy);

uint32_t cadaclysm_blacksmith_garment_fasten(struct CadaclysmBlacksmithGarment *g,
                                             uint32_t button,
                                             uint32_t hole,
                                             double accuracy);

uint32_t cadaclysm_blacksmith_garment_add_zipper(struct CadaclysmBlacksmithGarment *g,
                                                 uint32_t seam,
                                                 double tape_width,
                                                 double tooth_pitch,
                                                 double tooth_mass,
                                                 double stiffness,
                                                 double red,
                                                 double green,
                                                 double blue,
                                                 double accuracy);

bool cadaclysm_blacksmith_garment_remove_trim(struct CadaclysmBlacksmithGarment *g, uint32_t id);

bool cadaclysm_blacksmith_garment_move_trim(struct CadaclysmBlacksmithGarment *g,
                                            uint32_t id,
                                            double x,
                                            double y,
                                            double accuracy);

const double *cadaclysm_blacksmith_garment_trims(struct CadaclysmBlacksmithGarment *g,
                                                 size_t *count);

const double *cadaclysm_blacksmith_garment_trim_instances(struct CadaclysmBlacksmithGarment *g,
                                                          double accuracy,
                                                          size_t *count);

const double *cadaclysm_blacksmith_garment_trim_skipped(struct CadaclysmBlacksmithGarment *g,
                                                        double accuracy,
                                                        size_t *count);

bool cadaclysm_blacksmith_garment_trim_fits(const struct CadaclysmBlacksmithGarment *g,
                                            uint32_t id,
                                            double accuracy);

const double *cadaclysm_blacksmith_garment_cut_line(struct CadaclysmBlacksmithGarment *g,
                                                    uint32_t pattern,
                                                    double tolerance,
                                                    size_t *count);

const double *cadaclysm_blacksmith_garment_range_points(struct CadaclysmBlacksmithGarment *g,
                                                        uint32_t pattern,
                                                        double from,
                                                        double to,
                                                        double tolerance,
                                                        size_t *count);

char *cadaclysm_blacksmith_garment_to_aama(const struct CadaclysmBlacksmithGarment *g,
                                           double tolerance,
                                           const char *author);

struct CadaclysmBlacksmithGarment *cadaclysm_blacksmith_garment_from_aama(const char *text);

struct CadaclysmBlacksmithHeal *cadaclysm_blacksmith_healed(const struct CadaclysmBlacksmithSolid *solid,
                                                            double tolerance,
                                                            uint32_t flags);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_heal_body(const struct CadaclysmBlacksmithHeal *h);

void cadaclysm_blacksmith_heal_free(struct CadaclysmBlacksmithHeal *h);

bool cadaclysm_blacksmith_heal_summary(const struct CadaclysmBlacksmithHeal *h,
                                       uint32_t *counts,
                                       double *sizes);

uint32_t cadaclysm_blacksmith_heal_fixes(const struct CadaclysmBlacksmithHeal *h,
                                         uint32_t *items,
                                         double *sizes);

uint32_t cadaclysm_blacksmith_heal_refused(const struct CadaclysmBlacksmithHeal *h,
                                           uint32_t *items,
                                           double *sizes);

double cadaclysm_blacksmith_edge_tolerance(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t edge);

struct CadaclysmBlacksmithHealth *cadaclysm_blacksmith_health(const struct CadaclysmBlacksmithSolid *solid,
                                                              double tolerance,
                                                              bool mesh);

void cadaclysm_blacksmith_health_free(struct CadaclysmBlacksmithHealth *health);

bool cadaclysm_blacksmith_health_summary(const struct CadaclysmBlacksmithHealth *health,
                                         uint32_t *counts,
                                         double *sizes);

uint32_t cadaclysm_blacksmith_health_free_edges(const struct CadaclysmBlacksmithHealth *health,
                                                uint32_t *ids,
                                                double *sizes);

uint32_t cadaclysm_blacksmith_health_wires(const struct CadaclysmBlacksmithHealth *health,
                                           uint32_t *runs,
                                           double *sizes);

uint32_t cadaclysm_blacksmith_health_small(const struct CadaclysmBlacksmithHealth *health,
                                           uint32_t *items,
                                           double *sizes);

uint32_t cadaclysm_blacksmith_health_crack_edges(const struct CadaclysmBlacksmithHealth *health,
                                                 uint32_t *ids);

double cadaclysm_blacksmith_effective_tolerance(const struct CadaclysmBlacksmithSolid *const *solids,
                                                size_t count);

bool cadaclysm_blacksmith_solid_tolerances(const struct CadaclysmBlacksmithSolid *solid,
                                           double *absolute,
                                           double *angular);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_with_tolerances(const struct CadaclysmBlacksmithSolid *solid,
                                                                            double absolute,
                                                                            double angular);

double cadaclysm_blacksmith_vertex_tolerance(const struct CadaclysmBlacksmithSolid *solid,
                                             double x,
                                             double y,
                                             double z);

struct CadaclysmBlacksmithRecognize *cadaclysm_blacksmith_recognized(const struct CadaclysmBlacksmithSolid *solid,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_recognize_body(const struct CadaclysmBlacksmithRecognize *r);

void cadaclysm_blacksmith_recognize_free(struct CadaclysmBlacksmithRecognize *r);

bool cadaclysm_blacksmith_recognize_summary(const struct CadaclysmBlacksmithRecognize *r,
                                            uint32_t *counts,
                                            double *sizes);

uint32_t cadaclysm_blacksmith_recognize_faces(const struct CadaclysmBlacksmithRecognize *r,
                                              uint32_t *items,
                                              double *sizes);

uint32_t cadaclysm_blacksmith_recognize_refused(const struct CadaclysmBlacksmithRecognize *r,
                                                uint32_t *items,
                                                double *sizes);

uint32_t cadaclysm_blacksmith_recognize_edges(const struct CadaclysmBlacksmithRecognize *r,
                                              uint32_t *items,
                                              double *sizes);

struct CadaclysmBlacksmithHits *cadaclysm_blacksmith_profile_hits(const struct CadaclysmBlacksmithProfile *a,
                                                                  const struct CadaclysmBlacksmithProfile *b,
                                                                  double tolerance);

void cadaclysm_blacksmith_hits_free(struct CadaclysmBlacksmithHits *hits);

uint32_t cadaclysm_blacksmith_hit_count(const struct CadaclysmBlacksmithHits *hits);

bool cadaclysm_blacksmith_hit(const struct CadaclysmBlacksmithHits *hits,
                              uint32_t i,
                              struct CadaclysmBlacksmithHit *out);

struct CadaclysmBlacksmithHits *cadaclysm_blacksmith_solid_profile_hits(const struct CadaclysmBlacksmithSolid *solid,
                                                                        const struct CadaclysmBlacksmithProfile *profile,
                                                                        const double *frame,
                                                                        double tolerance,
                                                                        CadaclysmBlacksmithProgress progress,
                                                                        void *user);

uint32_t cadaclysm_blacksmith_hits_piece_count(const struct CadaclysmBlacksmithHits *hits);

bool cadaclysm_blacksmith_hits_piece(const struct CadaclysmBlacksmithHits *hits,
                                     uint32_t i,
                                     bool *inside,
                                     struct CadaclysmBlacksmithSpot *start,
                                     struct CadaclysmBlacksmithSpot *end);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_hits_piece_profile(const struct CadaclysmBlacksmithHits *hits,
                                                                           uint32_t i);

void cadaclysm_blacksmith_hlr_options_init(struct CadaclysmBlacksmithHlrOptions *options);

struct CadaclysmBlacksmithHlr *cadaclysm_blacksmith_hlr(const struct CadaclysmBlacksmithSolid *const *solids,
                                                        size_t count,
                                                        const struct CadaclysmBlacksmithHlrOptions *options);

struct CadaclysmBlacksmithHlr *cadaclysm_blacksmith_hlr_mesh(const struct CadaclysmBlacksmithTriangleMesh *const *meshes,
                                                             size_t count,
                                                             const struct CadaclysmBlacksmithHlrOptions *options);

uint32_t cadaclysm_blacksmith_hlr_line_count(const struct CadaclysmBlacksmithHlr *hlr);

bool cadaclysm_blacksmith_hlr_line(const struct CadaclysmBlacksmithHlr *hlr,
                                   uint32_t i,
                                   struct CadaclysmBlacksmithHlrLine *out);

bool cadaclysm_blacksmith_hlr_line_beziers2d(const struct CadaclysmBlacksmithHlr *hlr,
                                             uint32_t i,
                                             double *out);

bool cadaclysm_blacksmith_hlr_line_beziers3d(const struct CadaclysmBlacksmithHlr *hlr,
                                             uint32_t i,
                                             double *out);

bool cadaclysm_blacksmith_hlr_report(const struct CadaclysmBlacksmithHlr *hlr,
                                     struct CadaclysmBlacksmithHlrReport *out);

void cadaclysm_blacksmith_hlr_free(struct CadaclysmBlacksmithHlr *hlr);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_projected_outline(const struct CadaclysmBlacksmithSolid *const *solids,
                                                                              size_t count,
                                                                              const struct CadaclysmBlacksmithHlrOptions *options);

const char *cadaclysm_blacksmith_brep_layout_id(void);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_from_brep(const void *brep,
                                                                const char *layout_id);

struct CadaclysmBlacksmithInterpolator *cadaclysm_blacksmith_interpolator_new(const double *samples,
                                                                              uint32_t count,
                                                                              uint32_t dimension,
                                                                              bool cyclic);

uint32_t cadaclysm_blacksmith_interpolator_count(const struct CadaclysmBlacksmithInterpolator *interpolator);

uint32_t cadaclysm_blacksmith_interpolator_dimension(const struct CadaclysmBlacksmithInterpolator *interpolator);

bool cadaclysm_blacksmith_interpolator_cyclic(const struct CadaclysmBlacksmithInterpolator *interpolator);

bool cadaclysm_blacksmith_interpolator_at(const struct CadaclysmBlacksmithInterpolator *interpolator,
                                          double t,
                                          uint32_t mode,
                                          double *out,
                                          uint32_t out_len);

bool cadaclysm_blacksmith_interpolator_sample(const struct CadaclysmBlacksmithInterpolator *interpolator,
                                              const double *ts,
                                              uint32_t n,
                                              uint32_t mode,
                                              double *out,
                                              uint32_t out_len);

void cadaclysm_blacksmith_interpolator_free(struct CadaclysmBlacksmithInterpolator *interpolator);

struct CadaclysmBlacksmithExpression *cadaclysm_blacksmith_expression_parse(const char *text,
                                                                            const char *unit,
                                                                            uint32_t *at);

char *cadaclysm_blacksmith_expression_evaluate(const struct CadaclysmBlacksmithExpression *expression,
                                               const char *env,
                                               uint32_t *at);

char *cadaclysm_blacksmith_expression_names(const struct CadaclysmBlacksmithExpression *expression);

void cadaclysm_blacksmith_expression_free(struct CadaclysmBlacksmithExpression *expression);

struct CadaclysmBlacksmithPartEvaluation *cadaclysm_blacksmith_part_evaluate(const char *text,
                                                                             const char *configuration,
                                                                             const char *params,
                                                                             const char *read);

char *cadaclysm_blacksmith_part_evaluation_json(const struct CadaclysmBlacksmithPartEvaluation *evaluation);

uint32_t cadaclysm_blacksmith_part_evaluation_body_count(const struct CadaclysmBlacksmithPartEvaluation *evaluation);

char *cadaclysm_blacksmith_part_evaluation_body_name(const struct CadaclysmBlacksmithPartEvaluation *evaluation,
                                                     uint32_t body);

uint32_t cadaclysm_blacksmith_part_evaluation_solid_count(const struct CadaclysmBlacksmithPartEvaluation *evaluation,
                                                          uint32_t body);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_part_evaluation_solid(const struct CadaclysmBlacksmithPartEvaluation *evaluation,
                                                                            uint32_t body,
                                                                            uint32_t i);

void cadaclysm_blacksmith_part_evaluation_free(struct CadaclysmBlacksmithPartEvaluation *evaluation);

struct CadaclysmBlacksmithCheck *cadaclysm_blacksmith_check(const struct CadaclysmBlacksmithSolid *a,
                                                            const struct CadaclysmBlacksmithSolid *b,
                                                            const char *operation,
                                                            double tolerance,
                                                            CadaclysmBlacksmithProgress progress,
                                                            void *user);

void cadaclysm_blacksmith_check_free(struct CadaclysmBlacksmithCheck *check);

uint32_t cadaclysm_blacksmith_check_count(const struct CadaclysmBlacksmithCheck *check);

bool cadaclysm_blacksmith_check_finding(const struct CadaclysmBlacksmithCheck *check,
                                        uint32_t i,
                                        struct CadaclysmBlacksmithFinding *out);

struct CadaclysmBlacksmithDiagnostics *cadaclysm_blacksmith_check_diagnostics(const struct CadaclysmBlacksmithCheck *check);

struct CadaclysmBlacksmithDiagnostics *cadaclysm_blacksmith_document_diagnostics(const struct CadaclysmBlacksmithDocument *doc);

void cadaclysm_blacksmith_diagnostics_free(struct CadaclysmBlacksmithDiagnostics *diagnostics);

uint32_t cadaclysm_blacksmith_diagnostics_count(const struct CadaclysmBlacksmithDiagnostics *diagnostics);

const char *cadaclysm_blacksmith_diagnostics_level(const struct CadaclysmBlacksmithDiagnostics *diagnostics,
                                                   uint32_t i);

const char *cadaclysm_blacksmith_diagnostics_code(const struct CadaclysmBlacksmithDiagnostics *diagnostics,
                                                  uint32_t i);

const char *cadaclysm_blacksmith_diagnostics_message(const struct CadaclysmBlacksmithDiagnostics *diagnostics,
                                                     uint32_t i);

uint32_t cadaclysm_blacksmith_diagnostics_faces(const struct CadaclysmBlacksmithDiagnostics *diagnostics,
                                                uint32_t i,
                                                uint32_t *out);

uint32_t cadaclysm_blacksmith_diagnostics_edges(const struct CadaclysmBlacksmithDiagnostics *diagnostics,
                                                uint32_t i,
                                                uint32_t *out);

uint32_t cadaclysm_blacksmith_diagnostics_node_count(const struct CadaclysmBlacksmithDiagnostics *diagnostics,
                                                     uint32_t i);

const char *cadaclysm_blacksmith_diagnostics_node(const struct CadaclysmBlacksmithDiagnostics *diagnostics,
                                                  uint32_t i,
                                                  uint32_t k);

char *cadaclysm_blacksmith_diagnostics_json(const struct CadaclysmBlacksmithDiagnostics *diagnostics);

struct CadaclysmBlacksmithIntersection *cadaclysm_blacksmith_intersect(const struct CadaclysmBlacksmithSolid *a,
                                                                       const struct CadaclysmBlacksmithSolid *b,
                                                                       double tolerance,
                                                                       CadaclysmBlacksmithProgress progress,
                                                                       void *user);

struct CadaclysmBlacksmithIntersection *cadaclysm_blacksmith_self_intersect(const struct CadaclysmBlacksmithSolid *solid,
                                                                            double tolerance,
                                                                            CadaclysmBlacksmithProgress progress,
                                                                            void *user);

void cadaclysm_blacksmith_intersection_free(struct CadaclysmBlacksmithIntersection *intersection);

uint32_t cadaclysm_blacksmith_intersection_chain_count(const struct CadaclysmBlacksmithIntersection *intersection);

bool cadaclysm_blacksmith_intersection_chain(const struct CadaclysmBlacksmithIntersection *intersection,
                                             uint32_t i,
                                             struct CadaclysmBlacksmithChain *out);

bool cadaclysm_blacksmith_intersection_curve(const struct CadaclysmBlacksmithIntersection *intersection,
                                             uint32_t i,
                                             struct CadaclysmBlacksmithCurve *out);

uint32_t cadaclysm_blacksmith_intersection_overlap_count(const struct CadaclysmBlacksmithIntersection *intersection);

bool cadaclysm_blacksmith_intersection_overlap(const struct CadaclysmBlacksmithIntersection *intersection,
                                               uint32_t i,
                                               struct CadaclysmBlacksmithOverlap *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_tracked(const struct CadaclysmBlacksmithSolid *solid);

bool cadaclysm_blacksmith_solid_is_tracked(const struct CadaclysmBlacksmithSolid *solid);

uint64_t cadaclysm_blacksmith_face_id(const struct CadaclysmBlacksmithSolid *solid, uint32_t face);

uint32_t cadaclysm_blacksmith_face_with_id(const struct CadaclysmBlacksmithSolid *solid,
                                           uint64_t id);

uint32_t cadaclysm_blacksmith_face_origin_count(const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t face);

bool cadaclysm_blacksmith_face_origin_at(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t face,
                                         uint32_t i,
                                         uint32_t *operand,
                                         uint64_t *id);

uint64_t cadaclysm_blacksmith_edge_id(const struct CadaclysmBlacksmithSolid *solid, uint32_t edge);

uint32_t cadaclysm_blacksmith_edge_with_id(const struct CadaclysmBlacksmithSolid *solid,
                                           uint64_t id);

uint32_t cadaclysm_blacksmith_edge_origin_count(const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t edge);

bool cadaclysm_blacksmith_edge_origin_at(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t edge,
                                         uint32_t i,
                                         uint32_t *operand,
                                         uint64_t *id);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_origins_through(const struct CadaclysmBlacksmithSolid *out,
                                                                      const struct CadaclysmBlacksmithSolid *via);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const char *key,
                                                                     const char *value);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_without_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                                                        const char *key);

const char *cadaclysm_blacksmith_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                           const char *key);

uint32_t cadaclysm_blacksmith_attribute_count(const struct CadaclysmBlacksmithSolid *solid);

const char *cadaclysm_blacksmith_attribute_key_at(const struct CadaclysmBlacksmithSolid *solid,
                                                  uint32_t i);

const char *cadaclysm_blacksmith_attribute_value_at(const struct CadaclysmBlacksmithSolid *solid,
                                                    uint32_t i);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_face_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                                                          uint32_t face,
                                                                          const char *key,
                                                                          const char *value);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_without_face_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                                                             uint32_t face,
                                                                             const char *key);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_entity_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                                                            uint32_t kind,
                                                                            uint32_t index,
                                                                            const char *key,
                                                                            uint32_t value_type,
                                                                            const char *text,
                                                                            const double *numbers);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_without_entity_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                                                               uint32_t kind,
                                                                               uint32_t index,
                                                                               const char *key);

uint32_t cadaclysm_blacksmith_entity_attribute_count(const struct CadaclysmBlacksmithSolid *solid,
                                                     uint32_t kind,
                                                     uint32_t index);

const char *cadaclysm_blacksmith_entity_attribute_key_at(const struct CadaclysmBlacksmithSolid *solid,
                                                         uint32_t kind,
                                                         uint32_t index,
                                                         uint32_t i);

bool cadaclysm_blacksmith_entity_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t kind,
                                           uint32_t index,
                                           const char *key,
                                           uint32_t *value_type,
                                           double *numbers);

const char *cadaclysm_blacksmith_entity_attribute_text(const struct CadaclysmBlacksmithSolid *solid,
                                                       uint32_t kind,
                                                       uint32_t index,
                                                       const char *key);

const char *cadaclysm_blacksmith_face_attribute(const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t face,
                                                const char *key);

uint32_t cadaclysm_blacksmith_face_attribute_count(const struct CadaclysmBlacksmithSolid *solid,
                                                   uint32_t face);

const char *cadaclysm_blacksmith_face_attribute_key_at(const struct CadaclysmBlacksmithSolid *solid,
                                                       uint32_t face,
                                                       uint32_t i);

const char *cadaclysm_blacksmith_face_attribute_value_at(const struct CadaclysmBlacksmithSolid *solid,
                                                         uint32_t face,
                                                         uint32_t i);

struct CadaclysmBlacksmithHistory *cadaclysm_blacksmith_history(const struct CadaclysmBlacksmithSolid *out,
                                                                const struct CadaclysmBlacksmithSolid *const *inputs,
                                                                size_t count);

struct CadaclysmBlacksmithHistory *cadaclysm_blacksmith_edge_history(const struct CadaclysmBlacksmithSolid *out,
                                                                     const struct CadaclysmBlacksmithSolid *const *inputs,
                                                                     size_t count);

void cadaclysm_blacksmith_history_free(struct CadaclysmBlacksmithHistory *history);

uint32_t cadaclysm_blacksmith_history_kept_count(const struct CadaclysmBlacksmithHistory *history);

bool cadaclysm_blacksmith_history_kept_at(const struct CadaclysmBlacksmithHistory *history,
                                          uint32_t i,
                                          uint32_t *operand,
                                          uint64_t *id,
                                          uint64_t *out_id);

uint32_t cadaclysm_blacksmith_history_modified_count(const struct CadaclysmBlacksmithHistory *history);

bool cadaclysm_blacksmith_history_modified_at(const struct CadaclysmBlacksmithHistory *history,
                                              uint32_t i,
                                              uint32_t *operand,
                                              uint64_t *id);

uint32_t cadaclysm_blacksmith_history_modified_output_count(const struct CadaclysmBlacksmithHistory *history,
                                                            uint32_t i);

uint64_t cadaclysm_blacksmith_history_modified_output_at(const struct CadaclysmBlacksmithHistory *history,
                                                         uint32_t i,
                                                         uint32_t j);

uint32_t cadaclysm_blacksmith_history_generated_count(const struct CadaclysmBlacksmithHistory *history);

uint64_t cadaclysm_blacksmith_history_generated_at(const struct CadaclysmBlacksmithHistory *history,
                                                   uint32_t i);

uint32_t cadaclysm_blacksmith_history_deleted_count(const struct CadaclysmBlacksmithHistory *history);

bool cadaclysm_blacksmith_history_deleted_at(const struct CadaclysmBlacksmithHistory *history,
                                             uint32_t i,
                                             uint32_t *operand,
                                             uint64_t *id);

struct CadaclysmBlacksmithJointCandidates *cadaclysm_blacksmith_infer_joints(const struct CadaclysmBlacksmithSolid *a,
                                                                             const double *frame_a12,
                                                                             int32_t pick_a,
                                                                             bool pick_a_edge,
                                                                             const struct CadaclysmBlacksmithSolid *b,
                                                                             const double *frame_b12,
                                                                             int32_t pick_b,
                                                                             bool pick_b_edge,
                                                                             double tolerance);

uint32_t cadaclysm_blacksmith_joint_candidates_count(const struct CadaclysmBlacksmithJointCandidates *l);

bool cadaclysm_blacksmith_joint_candidate(const struct CadaclysmBlacksmithJointCandidates *l,
                                          uint32_t i,
                                          struct CadaclysmBlacksmithJointCandidate *out);

char *cadaclysm_blacksmith_joint_candidate_kind(const struct CadaclysmBlacksmithJointCandidates *l,
                                                uint32_t i);

char *cadaclysm_blacksmith_joint_candidate_reason(const struct CadaclysmBlacksmithJointCandidates *l,
                                                  uint32_t i);

void cadaclysm_blacksmith_joint_candidates_free(struct CadaclysmBlacksmithJointCandidates *l);

int32_t cadaclysm_blacksmith_face_point(const struct CadaclysmBlacksmithSolid *solid,
                                        uint32_t face,
                                        const double *p,
                                        double tolerance,
                                        struct CadaclysmBlacksmithFacePoint *out);

bool cadaclysm_blacksmith_face_inner_point(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t face,
                                           struct CadaclysmBlacksmithFacePoint *out);

int32_t cadaclysm_blacksmith_edge_point(const struct CadaclysmBlacksmithSolid *solid,
                                        uint32_t edge,
                                        const double *p,
                                        double tolerance,
                                        struct CadaclysmBlacksmithEdgePoint *out);

bool cadaclysm_blacksmith_edge_inner_point(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t edge,
                                           struct CadaclysmBlacksmithEdgePoint *out);

bool cadaclysm_blacksmith_face_size(const struct CadaclysmBlacksmithSolid *solid,
                                    uint32_t face,
                                    double *out);

bool cadaclysm_blacksmith_edge_convexity(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t edge,
                                         double angular_tolerance,
                                         uint32_t samples,
                                         struct CadaclysmBlacksmithEdgeConvexity *out);

bool cadaclysm_blacksmith_edges_convexity(const struct CadaclysmBlacksmithSolid *solid,
                                          double angular_tolerance,
                                          uint32_t *out);

int32_t cadaclysm_blacksmith_tangent_faces(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t face,
                                           double angular_tolerance,
                                           uint32_t *out);

int32_t cadaclysm_blacksmith_tangent_edges(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t edge,
                                           double angular_tolerance,
                                           uint32_t *out);

int32_t cadaclysm_blacksmith_tangent_face_groups(const struct CadaclysmBlacksmithSolid *solid,
                                                 double angular_tolerance,
                                                 uint32_t *out);

bool cadaclysm_blacksmith_angle_points(const double *a,
                                       const double *vertex,
                                       const double *b,
                                       double *out);

bool cadaclysm_blacksmith_angle_between(const struct CadaclysmBlacksmithSolid *a,
                                        uint32_t kind_a,
                                        uint32_t index_a,
                                        const struct CadaclysmBlacksmithSolid *b,
                                        uint32_t kind_b,
                                        uint32_t index_b,
                                        struct CadaclysmBlacksmithAngle *out);

bool cadaclysm_blacksmith_face_minimum_radius(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t face,
                                              uint32_t samples,
                                              struct CadaclysmBlacksmithMinimumRadius *out);

bool cadaclysm_blacksmith_profile_area_properties(const struct CadaclysmBlacksmithProfile *profile,
                                                  double accuracy,
                                                  struct CadaclysmBlacksmithAreaProperties *out);

bool cadaclysm_blacksmith_edge_convexity_at(const struct CadaclysmBlacksmithSolid *solid,
                                            uint32_t edge,
                                            double t,
                                            double angular_tolerance,
                                            double *out);

int32_t cadaclysm_blacksmith_edge_is_smooth_manifold(const struct CadaclysmBlacksmithSolid *solid,
                                                     uint32_t edge,
                                                     double angular_tolerance);

bool cadaclysm_blacksmith_face_curvature_at(const struct CadaclysmBlacksmithSolid *solid,
                                            uint32_t face,
                                            const double *point,
                                            struct CadaclysmBlacksmithFaceCurvature *out);

bool cadaclysm_blacksmith_face_curvature_map(const struct CadaclysmBlacksmithSolid *solid,
                                             uint32_t face,
                                             uint32_t samples,
                                             struct CadaclysmBlacksmithFaceCurvatureMap *out);

bool cadaclysm_blacksmith_face_slope(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t face,
                                     const double *direction,
                                     uint32_t samples,
                                     struct CadaclysmBlacksmithFaceSlope *out);

bool cadaclysm_blacksmith_points_deviation(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t face,
                                           const double *points,
                                           size_t count,
                                           double tolerance,
                                           struct CadaclysmBlacksmithDeviation *out);

bool cadaclysm_blacksmith_faces_deviation(const struct CadaclysmBlacksmithSolid *a,
                                          uint32_t face_a,
                                          const struct CadaclysmBlacksmithSolid *b,
                                          uint32_t face_b,
                                          uint32_t samples,
                                          double tolerance,
                                          struct CadaclysmBlacksmithDeviation *out);

bool cadaclysm_blacksmith_face_tangent_plane_at_edge(const struct CadaclysmBlacksmithSolid *solid,
                                                     uint32_t face,
                                                     uint32_t edge,
                                                     double t,
                                                     struct CadaclysmBlacksmithEdgeTangentPlane *out);

bool cadaclysm_blacksmith_mass_properties(const struct CadaclysmBlacksmithSolid *solid,
                                          double accuracy,
                                          struct CadaclysmBlacksmithMassProperties *out);

bool cadaclysm_blacksmith_face_area(const struct CadaclysmBlacksmithSolid *solid,
                                    uint32_t face,
                                    double accuracy,
                                    struct CadaclysmBlacksmithFaceArea *out);

bool cadaclysm_blacksmith_faces_mass(const struct CadaclysmBlacksmithSolid *solid,
                                     const uint32_t *faces,
                                     size_t count,
                                     double accuracy,
                                     struct CadaclysmBlacksmithAreaMass *out);

bool cadaclysm_blacksmith_edges_mass(const struct CadaclysmBlacksmithSolid *solid,
                                     const uint32_t *edges,
                                     size_t count,
                                     double accuracy,
                                     struct CadaclysmBlacksmithLengthMass *out);

bool cadaclysm_blacksmith_oriented_box(const struct CadaclysmBlacksmithSolid *solid,
                                       double accuracy,
                                       struct CadaclysmBlacksmithOrientedBox *out);

bool cadaclysm_blacksmith_edge_length(const struct CadaclysmBlacksmithSolid *solid,
                                      uint32_t edge,
                                      double accuracy,
                                      struct CadaclysmBlacksmithLength *out);

bool cadaclysm_blacksmith_profile_length(const struct CadaclysmBlacksmithProfile *profile,
                                         double accuracy,
                                         struct CadaclysmBlacksmithLength *out);

bool cadaclysm_blacksmith_closest(const struct CadaclysmBlacksmithSolid *a,
                                  const struct CadaclysmBlacksmithSolid *b,
                                  double tolerance,
                                  CadaclysmBlacksmithProgress progress,
                                  void *user,
                                  struct CadaclysmBlacksmithClosest *out);

int32_t cadaclysm_blacksmith_closest_point(const struct CadaclysmBlacksmithSolid *solid,
                                           const double *p,
                                           double max_distance,
                                           double tolerance,
                                           struct CadaclysmBlacksmithPointFoot *out);

struct CadaclysmBlacksmithProjector *cadaclysm_blacksmith_projector_new(const struct CadaclysmBlacksmithSolid *solid,
                                                                        double tolerance);

int32_t cadaclysm_blacksmith_projector_closest_point(const struct CadaclysmBlacksmithProjector *projector,
                                                     const double *p,
                                                     double max_distance,
                                                     struct CadaclysmBlacksmithPointFoot *out);

void cadaclysm_blacksmith_projector_free(struct CadaclysmBlacksmithProjector *projector);

int32_t cadaclysm_blacksmith_face_closest_point(const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t face,
                                                const double *p,
                                                struct CadaclysmBlacksmithPointFoot *out);

int32_t cadaclysm_blacksmith_edge_closest_point(const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t edge,
                                                const double *p,
                                                double *out);

int32_t cadaclysm_blacksmith_nurbs_curve_closest_point(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                       const double *p,
                                                       double *out);

int32_t cadaclysm_blacksmith_nurbs_curve_closest_point_within(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                              const double *p,
                                                              double max_distance,
                                                              double *out);

int32_t cadaclysm_blacksmith_nurbs_curve_closest_points(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                        const struct CadaclysmBlacksmithNurbsCurve *b,
                                                        double max_distance,
                                                        struct CadaclysmBlacksmithCurvePair *out);

int32_t cadaclysm_blacksmith_curve_closest_points(const struct CadaclysmBlacksmithSolid *solid,
                                                  const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                  double max_distance,
                                                  double tolerance,
                                                  struct CadaclysmBlacksmithCurveBodyFoot *out);

int32_t cadaclysm_blacksmith_projector_curve_closest_points(const struct CadaclysmBlacksmithProjector *projector,
                                                            const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                            double max_distance,
                                                            struct CadaclysmBlacksmithCurveBodyFoot *out);

int32_t cadaclysm_blacksmith_nurbs_curve_closest_object(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                        const uint8_t *kinds,
                                                        uint32_t count,
                                                        const struct CadaclysmBlacksmithSolid *const *solids,
                                                        uint32_t n_solids,
                                                        const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                        uint32_t n_curves,
                                                        const double *points,
                                                        uint32_t n_points,
                                                        const struct CadaclysmBlacksmithProjector *const *projectors,
                                                        uint32_t n_projectors,
                                                        const struct CadaclysmBlacksmithTriangleMesh *const *meshes,
                                                        uint32_t n_meshes,
                                                        const struct CadaclysmBlacksmithNurbsSurface *const *surfaces,
                                                        uint32_t n_surfaces,
                                                        double max_distance,
                                                        double tolerance,
                                                        struct CadaclysmBlacksmithNearestObject *out);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_new(const double *positions,
                                                                               uint32_t vertex_count,
                                                                               const uint32_t *indices,
                                                                               uint32_t triangle_count);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_solid_triangle_mesh(const struct CadaclysmBlacksmithSolid *solid,
                                                                                 double tolerance);

void cadaclysm_blacksmith_triangle_mesh_free(struct CadaclysmBlacksmithTriangleMesh *mesh);

uint32_t cadaclysm_blacksmith_triangle_mesh_vertex_count(const struct CadaclysmBlacksmithTriangleMesh *mesh);

uint32_t cadaclysm_blacksmith_triangle_mesh_triangle_count(const struct CadaclysmBlacksmithTriangleMesh *mesh);

bool cadaclysm_blacksmith_triangle_mesh_measure(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                double *out);

bool cadaclysm_blacksmith_triangle_mesh_bounds(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                               double *out);

int32_t cadaclysm_blacksmith_triangle_mesh_closest_point(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                         const double *p,
                                                         double max_distance,
                                                         struct CadaclysmBlacksmithMeshPoint *out);

int32_t cadaclysm_blacksmith_triangle_mesh_curve_closest_points(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                double max_distance,
                                                                struct CadaclysmBlacksmithCurveMeshFoot *out);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_new(const double *points,
                                                                               uint32_t n_u,
                                                                               uint32_t n_v,
                                                                               uint32_t degree_u,
                                                                               uint32_t degree_v,
                                                                               const double *weights,
                                                                               const double *knots_u,
                                                                               uint32_t n_knots_u,
                                                                               const double *knots_v,
                                                                               uint32_t n_knots_v);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_solid_face_surface(const struct CadaclysmBlacksmithSolid *solid,
                                                                                uint32_t face);

void cadaclysm_blacksmith_nurbs_surface_free(struct CadaclysmBlacksmithNurbsSurface *surface);

bool cadaclysm_blacksmith_nurbs_surface_degrees(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                uint32_t *out);

bool cadaclysm_blacksmith_nurbs_surface_counts(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                               uint32_t *out);

bool cadaclysm_blacksmith_nurbs_surface_domain(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                               double *out);

bool cadaclysm_blacksmith_nurbs_surface_point_at(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                 double u,
                                                 double v,
                                                 double *out);

bool cadaclysm_blacksmith_nurbs_surface_normal_at(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                  double u,
                                                  double v,
                                                  double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_nurbs_surface_to_sheet(const struct CadaclysmBlacksmithNurbsSurface *surface);

int32_t cadaclysm_blacksmith_nurbs_surface_closest_point(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                         const double *p,
                                                         double max_distance,
                                                         struct CadaclysmBlacksmithSurfacePoint *out);

int32_t cadaclysm_blacksmith_nurbs_surface_curve_closest_points(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                double max_distance,
                                                                struct CadaclysmBlacksmithCurveSurfaceFoot *out);

bool cadaclysm_blacksmith_nurbs_surface_control_points(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                       double *xyz);

bool cadaclysm_blacksmith_nurbs_surface_weights(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                double *w);

bool cadaclysm_blacksmith_nurbs_surface_knots(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                              uint32_t dir,
                                              double *k);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_elevated(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                                    uint32_t dir,
                                                                                    uint32_t by);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_knot_inserted(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                                         uint32_t dir,
                                                                                         double t,
                                                                                         uint32_t times);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_knots_refined(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                                         uint32_t dir,
                                                                                         const double *knots,
                                                                                         uint32_t count);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_knot_removed(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                                        uint32_t dir,
                                                                                        double t,
                                                                                        uint32_t times,
                                                                                        double tolerance,
                                                                                        uint32_t *removed);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_offset(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                                  double distance,
                                                                                  double tolerance,
                                                                                  double *error_out);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_reduce_degree(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                                         uint32_t dir,
                                                                                         uint32_t degree,
                                                                                         double tolerance,
                                                                                         double *deviation_out);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_extended(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                                    uint32_t side,
                                                                                    double length);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_merge(const struct CadaclysmBlacksmithNurbsSurface *a,
                                                                                 const struct CadaclysmBlacksmithNurbsSurface *b,
                                                                                 double tolerance);

bool cadaclysm_blacksmith_nurbs_surface_tween(const struct CadaclysmBlacksmithNurbsSurface *a,
                                              const struct CadaclysmBlacksmithNurbsSurface *b,
                                              uint32_t count,
                                              struct CadaclysmBlacksmithNurbsSurface **out);

bool cadaclysm_blacksmith_nurbs_surface_tween_with(const struct CadaclysmBlacksmithNurbsSurface *a,
                                                   const struct CadaclysmBlacksmithNurbsSurface *b,
                                                   uint32_t count,
                                                   uint32_t method,
                                                   uint32_t samples,
                                                   bool align,
                                                   double tolerance,
                                                   struct CadaclysmBlacksmithNurbsSurface **out);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_lined_up(const struct CadaclysmBlacksmithNurbsSurface *a,
                                                                                    const struct CadaclysmBlacksmithNurbsSurface *b,
                                                                                    double tolerance,
                                                                                    uint32_t *orientation_out);

bool cadaclysm_blacksmith_nurbs_surface_second_derivatives(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                           double u,
                                                           double v,
                                                           double *out);

bool cadaclysm_blacksmith_nurbs_surface_curvature(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                  double u,
                                                  double v,
                                                  struct CadaclysmBlacksmithSurfaceCurvature *out);

bool cadaclysm_blacksmith_nurbs_surface_third_derivatives(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                          double u,
                                                          double v,
                                                          double *out);

bool cadaclysm_blacksmith_nurbs_surface_curvature_derivative(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                             double u,
                                                             double v,
                                                             const double *direction,
                                                             struct CadaclysmBlacksmithCurvatureDerivative *out);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_hermite(const double *u,
                                                                                   uint32_t n_u,
                                                                                   const double *v,
                                                                                   uint32_t n_v,
                                                                                   const double *points,
                                                                                   const double *du,
                                                                                   const double *dv,
                                                                                   const double *twists);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_merge(const struct CadaclysmBlacksmithSolid *a,
                                                            const struct CadaclysmBlacksmithSolid *b,
                                                            double tolerance,
                                                            CadaclysmBlacksmithProgress progress,
                                                            void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fill_cells(const struct CadaclysmBlacksmithSolid *const *bodies,
                                                                 size_t count,
                                                                 const double *points,
                                                                 size_t point_count,
                                                                 bool fuse,
                                                                 double tolerance);

struct CadaclysmBlacksmithRegions *cadaclysm_blacksmith_regions(const struct CadaclysmBlacksmithSolid *solid);

uint32_t cadaclysm_blacksmith_regions_count(const struct CadaclysmBlacksmithRegions *regions);

bool cadaclysm_blacksmith_regions_at(const struct CadaclysmBlacksmithRegions *regions,
                                     uint32_t i,
                                     struct CadaclysmBlacksmithRegion *out);

bool cadaclysm_blacksmith_regions_side_at(const struct CadaclysmBlacksmithRegions *regions,
                                          uint32_t i,
                                          uint32_t k,
                                          struct CadaclysmBlacksmithFaceSide *out);

void cadaclysm_blacksmith_regions_free(struct CadaclysmBlacksmithRegions *regions);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_region_solid(const struct CadaclysmBlacksmithSolid *solid,
                                                                   uint32_t region);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_mid_surface(const struct CadaclysmBlacksmithSolid *solid,
                                                                        double max_thickness,
                                                                        double tolerance);

uint32_t cadaclysm_blacksmith_solid_mid_surface_patches(const struct CadaclysmBlacksmithSolid *solid,
                                                        double max_thickness,
                                                        double tolerance,
                                                        double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_solid_middle_path(const struct CadaclysmBlacksmithSolid *solid,
                                                                             uint32_t start,
                                                                             uint32_t end,
                                                                             double tolerance,
                                                                             double *error_out);

uint32_t cadaclysm_blacksmith_contiguous_edges(const struct CadaclysmBlacksmithSolid *const *solids,
                                               size_t count,
                                               double tolerance,
                                               double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_feature(const struct CadaclysmBlacksmithProfile *profile,
                                                                      const double *frame,
                                                                      const double *spec,
                                                                      const struct CadaclysmBlacksmithSolid *target,
                                                                      const struct CadaclysmBlacksmithSolid *bound,
                                                                      double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_revolve_feature(const struct CadaclysmBlacksmithProfile *profile,
                                                                      const double *frame,
                                                                      const double *axis,
                                                                      const double *spec,
                                                                      const struct CadaclysmBlacksmithSolid *target,
                                                                      const struct CadaclysmBlacksmithSolid *bound,
                                                                      double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sweep_feature(const struct CadaclysmBlacksmithProfile *profile,
                                                                    const double *frame,
                                                                    const struct CadaclysmBlacksmithSweepPath *path,
                                                                    const double *spec,
                                                                    const struct CadaclysmBlacksmithSolid *target,
                                                                    const struct CadaclysmBlacksmithSolid *bound,
                                                                    double tolerance);

bool cadaclysm_blacksmith_triangle_mesh_positions(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                  double *out);

bool cadaclysm_blacksmith_triangle_mesh_indices(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                uint32_t *out);

bool cadaclysm_blacksmith_triangle_mesh_check(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                              uint32_t *counts);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_repair(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                  double weld_tolerance,
                                                                                  uint32_t *report);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_fill_holes(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                      uint32_t max_edges,
                                                                                      uint32_t *filled);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_smooth(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                  uint32_t iterations,
                                                                                  double factor,
                                                                                  uint32_t method,
                                                                                  bool keep_boundary);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_shell(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                 double thickness,
                                                                                 uint32_t direction);

int64_t cadaclysm_blacksmith_triangle_mesh_self_intersections(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                              uint32_t *pairs,
                                                              double *points,
                                                              uint32_t capacity);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_box(const double *min,
                                                                               const double *max,
                                                                               uint32_t nx,
                                                                               uint32_t ny,
                                                                               uint32_t nz);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_plane(const double *origin,
                                                                                 const double *x_axis,
                                                                                 const double *y_axis,
                                                                                 uint32_t nx,
                                                                                 uint32_t ny);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_sphere(const double *centre,
                                                                                  double radius,
                                                                                  uint32_t segments,
                                                                                  uint32_t rings);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_ico_sphere(const double *centre,
                                                                                      double radius,
                                                                                      uint32_t subdivisions);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_quad_sphere(const double *centre,
                                                                                       double radius,
                                                                                       uint32_t subdivisions);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_cylinder(const double *base,
                                                                                    const double *top,
                                                                                    double radius,
                                                                                    uint32_t segments,
                                                                                    bool caps);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_cone(const double *base,
                                                                                const double *apex,
                                                                                double radius,
                                                                                uint32_t segments,
                                                                                bool cap);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_torus(const double *centre,
                                                                                 const double *axis,
                                                                                 double major,
                                                                                 double minor,
                                                                                 uint32_t segments,
                                                                                 uint32_t tube_segments);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_from_polylines(const double *points,
                                                                                          const uint32_t *loop_counts,
                                                                                          size_t loop_count);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_pipe(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                double radius,
                                                                                uint32_t segments,
                                                                                double tolerance,
                                                                                bool caps);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_extrusion(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                     const double *direction,
                                                                                     double tolerance);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_boolean(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                   const struct CadaclysmBlacksmithTriangleMesh *other,
                                                                                   uint32_t op);

bool cadaclysm_blacksmith_triangle_mesh_split(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                              const struct CadaclysmBlacksmithTriangleMesh *other,
                                              struct CadaclysmBlacksmithTriangleMesh **outside,
                                              struct CadaclysmBlacksmithTriangleMesh **inside);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_subdivide(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                     uint32_t levels,
                                                                                     bool smooth);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_reduce(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                  uint32_t target_triangles);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_collapse_short_edges(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                                double min_length,
                                                                                                uint32_t *collapsed);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_offset(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                  double distance);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_heal_naked_edges(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                            double distance,
                                                                                            uint32_t *healed);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_unweld(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                  double angle);

bool cadaclysm_blacksmith_triangle_mesh_point_at(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                 uint32_t triangle,
                                                 const double *barycentric,
                                                 double *out);

bool cadaclysm_blacksmith_triangle_mesh_normal_at(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                  uint32_t triangle,
                                                  const double *barycentric,
                                                  double *out);

bool cadaclysm_blacksmith_triangle_mesh_unwrap(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                               double max_angle,
                                               double *uvs,
                                               uint32_t *charts,
                                               uint32_t *chart_count);

bool cadaclysm_blacksmith_triangle_mesh_project_uvs(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                    uint32_t projection,
                                                    const double *origin,
                                                    const double *z_axis,
                                                    const double *x_axis,
                                                    const double *size,
                                                    double *uvs);

bool cadaclysm_blacksmith_triangle_mesh_vertex_colours(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                       const uint8_t *image,
                                                       size_t image_len,
                                                       const double *uvs,
                                                       size_t uv_count,
                                                       uint32_t filter,
                                                       uint32_t wrap,
                                                       uint32_t v_origin,
                                                       double *colours);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_new(const double *xyz,
                                                                           size_t count,
                                                                           const double *weights,
                                                                           uint32_t degree,
                                                                           const double *knots,
                                                                           size_t knot_count);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_through(const double *xyz,
                                                                               size_t count,
                                                                               uint32_t degree,
                                                                               bool closed,
                                                                               const double *start,
                                                                               const double *end);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_fit(const double *xyz,
                                                                           size_t count,
                                                                           uint32_t degree,
                                                                           double tolerance,
                                                                           double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_fair(const double *xyz,
                                                                            size_t count,
                                                                            uint32_t degree,
                                                                            double tolerance,
                                                                            bool no_inflection,
                                                                            double span_from,
                                                                            double span_to,
                                                                            double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_faired(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                              uint32_t degree,
                                                                              double tolerance,
                                                                              bool no_inflection,
                                                                              double span_from,
                                                                              double span_to,
                                                                              double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_from_edge(const struct CadaclysmBlacksmithSolid *solid,
                                                                                 uint32_t edge);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_from_face_isocurve(const struct CadaclysmBlacksmithSolid *solid,
                                                                                          uint32_t face,
                                                                                          bool along_u,
                                                                                          double at);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_blend(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                                             bool a_end,
                                                                             const struct CadaclysmBlacksmithNurbsCurve *b,
                                                                             bool b_end,
                                                                             uint32_t continuity,
                                                                             double bulge);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_projected_to_plane(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                          const double *origin,
                                                                                          const double *normal,
                                                                                          const double *direction);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_projected_to_face(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                         const struct CadaclysmBlacksmithSolid *solid,
                                                                                         uint32_t face,
                                                                                         const double *direction,
                                                                                         double tolerance,
                                                                                         double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_offset_on_sheet(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                       const struct CadaclysmBlacksmithSolid *solid,
                                                                                       double distance,
                                                                                       double tolerance,
                                                                                       double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_pulled_back(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                   const struct CadaclysmBlacksmithSolid *solid,
                                                                                   uint32_t face,
                                                                                   double tolerance,
                                                                                   double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_pushed_up(const struct CadaclysmBlacksmithNurbsCurve *uv,
                                                                                 const struct CadaclysmBlacksmithSolid *solid,
                                                                                 uint32_t face,
                                                                                 double tolerance,
                                                                                 double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_fitted_to_face(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                      const struct CadaclysmBlacksmithSolid *solid,
                                                                                      uint32_t face,
                                                                                      const double *direction,
                                                                                      const double *knots,
                                                                                      size_t knot_count,
                                                                                      double tolerance,
                                                                                      double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_offset(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                              double distance,
                                                                              const double *direction,
                                                                              double tolerance,
                                                                              double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_offset_normal_to_sheet(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                              const struct CadaclysmBlacksmithSolid *solid,
                                                                                              double distance,
                                                                                              double tolerance,
                                                                                              double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_offset_tangent_to_sheet(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                               const struct CadaclysmBlacksmithSolid *solid,
                                                                                               double distance,
                                                                                               double tolerance,
                                                                                               double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_through_on_face(const struct CadaclysmBlacksmithSolid *solid,
                                                                                       uint32_t face,
                                                                                       const double *xyz,
                                                                                       size_t count,
                                                                                       bool closed,
                                                                                       double tolerance,
                                                                                       double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_through_uv_on_face(const struct CadaclysmBlacksmithSolid *solid,
                                                                                          uint32_t face,
                                                                                          const double *uv,
                                                                                          size_t count,
                                                                                          bool closed,
                                                                                          double tolerance,
                                                                                          double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_short_path_on_face(const struct CadaclysmBlacksmithSolid *solid,
                                                                                          uint32_t face,
                                                                                          const double *a,
                                                                                          const double *b,
                                                                                          double tolerance,
                                                                                          double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_pulled_to_face(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                      const struct CadaclysmBlacksmithSolid *solid,
                                                                                      uint32_t face,
                                                                                      double tolerance,
                                                                                      double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_reversed(const struct CadaclysmBlacksmithNurbsCurve *curve);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_trimmed(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                               double t0,
                                                                               double t1);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_extended(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                bool at_start,
                                                                                double length);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_elevated(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                uint32_t by);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_joined(const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                              size_t count,
                                                                              double tolerance);

bool cadaclysm_blacksmith_nurbs_curve_tween(const struct CadaclysmBlacksmithNurbsCurve *a,
                                            const struct CadaclysmBlacksmithNurbsCurve *b,
                                            uint32_t count,
                                            uint32_t method,
                                            uint32_t samples,
                                            bool align,
                                            double tolerance,
                                            struct CadaclysmBlacksmithNurbsCurve **out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_transformed(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                   const double *matrix);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_clone(const struct CadaclysmBlacksmithNurbsCurve *curve);

void cadaclysm_blacksmith_nurbs_curve_free(struct CadaclysmBlacksmithNurbsCurve *curve);

uint32_t cadaclysm_blacksmith_nurbs_curve_degree(const struct CadaclysmBlacksmithNurbsCurve *curve);

uint32_t cadaclysm_blacksmith_nurbs_curve_control_count(const struct CadaclysmBlacksmithNurbsCurve *curve);

uint32_t cadaclysm_blacksmith_nurbs_curve_knot_count(const struct CadaclysmBlacksmithNurbsCurve *curve);

bool cadaclysm_blacksmith_nurbs_curve_control_points(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                     double *xyz);

bool cadaclysm_blacksmith_nurbs_curve_weights(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                              double *w);

bool cadaclysm_blacksmith_nurbs_curve_knots(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                            double *k);

bool cadaclysm_blacksmith_nurbs_curve_is_rational(const struct CadaclysmBlacksmithNurbsCurve *curve);

bool cadaclysm_blacksmith_nurbs_curve_is_closed(const struct CadaclysmBlacksmithNurbsCurve *curve);

bool cadaclysm_blacksmith_nurbs_curve_domain(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                             double *out);

bool cadaclysm_blacksmith_nurbs_curve_point(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                            double t,
                                            double *out);

bool cadaclysm_blacksmith_nurbs_curve_derivatives(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                  double t,
                                                  uint32_t order,
                                                  double *out);

bool cadaclysm_blacksmith_nurbs_curve_torsion(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                              double t,
                                              double *out);

bool cadaclysm_blacksmith_nurbs_curve_perpendicular_frames(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                           const double *ts,
                                                           size_t count,
                                                           double *out);

bool cadaclysm_blacksmith_nurbs_curve_recognize(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                double tolerance,
                                                double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_reduce_degree(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                     uint32_t degree,
                                                                                     double tolerance,
                                                                                     double *deviation_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_set_end_condition(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                         uint32_t end,
                                                                                         const double *values,
                                                                                         uint32_t count);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_hermite(const double *points,
                                                                               const double *tangents,
                                                                               size_t count);

bool cadaclysm_blacksmith_nurbs_curve_curvature(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                double t,
                                                struct CadaclysmBlacksmithCurvature *out);

bool cadaclysm_blacksmith_nurbs_curve_length(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                             double accuracy,
                                             struct CadaclysmBlacksmithLength *out);

bool cadaclysm_blacksmith_nurbs_curve_point_at_length(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                      double s,
                                                      double accuracy,
                                                      struct CadaclysmBlacksmithAt *out);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_divide_by_count(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                    uint32_t n,
                                                                                    double accuracy);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_divide_by_length(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                     double step,
                                                                                     double accuracy);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_plane_hits(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                               const double *origin,
                                                                               const double *normal);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_inflections(const struct CadaclysmBlacksmithNurbsCurve *curve);

bool cadaclysm_blacksmith_nurbs_curve_knot_continuity(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                      struct CadaclysmBlacksmithKnotContinuity *out);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_face_hits(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                              const struct CadaclysmBlacksmithSolid *solid,
                                                                              uint32_t face,
                                                                              double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_loft_curves(const struct CadaclysmBlacksmithNurbsCurve *const *sections,
                                                                  size_t count,
                                                                  uint32_t degree,
                                                                  bool loose,
                                                                  bool closed);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sweep_rail(const struct CadaclysmBlacksmithNurbsCurve *rail,
                                                                 const struct CadaclysmBlacksmithNurbsCurve *const *sections,
                                                                 size_t count,
                                                                 uint32_t frame,
                                                                 const double *up,
                                                                 double tolerance,
                                                                 double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sweep_two_rails(const struct CadaclysmBlacksmithNurbsCurve *rail_a,
                                                                      const struct CadaclysmBlacksmithNurbsCurve *rail_b,
                                                                      const struct CadaclysmBlacksmithNurbsCurve *const *sections,
                                                                      size_t count,
                                                                      double tolerance,
                                                                      double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_edge_surface(const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                   size_t count,
                                                                   double tolerance,
                                                                   double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_network_surface(const struct CadaclysmBlacksmithNurbsCurve *const *u_curves,
                                                                      size_t u_count,
                                                                      const struct CadaclysmBlacksmithNurbsCurve *const *v_curves,
                                                                      size_t v_count,
                                                                      double tolerance,
                                                                      double *error_out);

bool cadaclysm_blacksmith_continuity(const struct CadaclysmBlacksmithSolid *a,
                                     uint32_t face_a,
                                     uint32_t side_a,
                                     const struct CadaclysmBlacksmithSolid *b,
                                     uint32_t face_b,
                                     uint32_t side_b,
                                     uint32_t samples,
                                     struct CadaclysmBlacksmithContinuity *out);

bool cadaclysm_blacksmith_edge_continuity(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t edge,
                                          uint32_t samples,
                                          struct CadaclysmBlacksmithContinuity *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_surface_faired(const struct CadaclysmBlacksmithSolid *solid,
                                                                     uint32_t face,
                                                                     double tolerance,
                                                                     uint32_t degree,
                                                                     uint32_t controls_u,
                                                                     uint32_t controls_v,
                                                                     const int32_t *keep,
                                                                     uint32_t no_inflection,
                                                                     double *error_out);

bool cadaclysm_blacksmith_curvature_turns(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t face,
                                          uint32_t samples,
                                          struct CadaclysmBlacksmithCurvatureTurns *out);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_curvature_turn_points(const struct CadaclysmBlacksmithSolid *solid,
                                                                              uint32_t face,
                                                                              uint32_t samples,
                                                                              bool mean);

bool cadaclysm_blacksmith_highlight_kink(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t edge,
                                         uint32_t samples,
                                         struct CadaclysmBlacksmithHighlightKink *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_match_side(const struct CadaclysmBlacksmithSolid *a,
                                                                 uint32_t face_a,
                                                                 uint32_t side_a,
                                                                 const struct CadaclysmBlacksmithSolid *b,
                                                                 uint32_t face_b,
                                                                 uint32_t side_b,
                                                                 uint32_t level);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_blend_sides(const struct CadaclysmBlacksmithSolid *a,
                                                                  uint32_t face_a,
                                                                  uint32_t side_a,
                                                                  const struct CadaclysmBlacksmithSolid *b,
                                                                  uint32_t face_b,
                                                                  uint32_t side_b,
                                                                  uint32_t level,
                                                                  double bulge);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_n_sided_patch(const struct CadaclysmBlacksmithPatchBoundary *boundaries,
                                                                    size_t count,
                                                                    double bulge,
                                                                    double tolerance,
                                                                    struct CadaclysmBlacksmithPatchReport *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_n_sided_patch_guided(const struct CadaclysmBlacksmithPatchBoundary *boundaries,
                                                                           size_t count,
                                                                           const struct CadaclysmBlacksmithNurbsCurve *const *guides,
                                                                           size_t guide_count,
                                                                           const double *points,
                                                                           size_t point_count,
                                                                           double bulge,
                                                                           double tolerance,
                                                                           struct CadaclysmBlacksmithPatchReport *report_out,
                                                                           double *guide_deviation_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_loft_matched(const struct CadaclysmBlacksmithNurbsCurve *const *sections,
                                                                   size_t count,
                                                                   uint32_t degree,
                                                                   const struct CadaclysmBlacksmithFaceMatch *start,
                                                                   const struct CadaclysmBlacksmithFaceMatch *end,
                                                                   struct CadaclysmBlacksmithContinuity *start_out,
                                                                   struct CadaclysmBlacksmithContinuity *end_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_network_surface_matched(const struct CadaclysmBlacksmithNurbsCurve *const *u_curves,
                                                                              size_t u_count,
                                                                              const struct CadaclysmBlacksmithNurbsCurve *const *v_curves,
                                                                              size_t v_count,
                                                                              const struct CadaclysmBlacksmithFaceMatch *sides,
                                                                              double tolerance,
                                                                              double *error_out,
                                                                              struct CadaclysmBlacksmithContinuity *sides_out);

bool cadaclysm_blacksmith_nurbs_curve_curvature_derivative(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                           double t,
                                                           double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_surfaces(const struct CadaclysmBlacksmithSolid *a,
                                                                      uint32_t face_a,
                                                                      const struct CadaclysmBlacksmithSolid *b,
                                                                      uint32_t face_b,
                                                                      double radius_start,
                                                                      double radius_end,
                                                                      bool flip_a,
                                                                      bool flip_b,
                                                                      double tolerance,
                                                                      struct CadaclysmBlacksmithNurbsCurve **rail_a,
                                                                      struct CadaclysmBlacksmithNurbsCurve **rail_b,
                                                                      double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_face_blend(const struct CadaclysmBlacksmithSolid *a,
                                                                 const uint32_t *faces_a,
                                                                 size_t face_count_a,
                                                                 bool flip_a,
                                                                 const struct CadaclysmBlacksmithSolid *b,
                                                                 const uint32_t *faces_b,
                                                                 size_t face_count_b,
                                                                 bool flip_b,
                                                                 const double *shares,
                                                                 const double *radii,
                                                                 size_t station_count,
                                                                 int32_t cliff_edge,
                                                                 const double *help,
                                                                 double tolerance,
                                                                 struct CadaclysmBlacksmithNurbsCurve **rail_a,
                                                                 struct CadaclysmBlacksmithNurbsCurve **rail_b,
                                                                 double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_hold_line_blend(const struct CadaclysmBlacksmithSolid *a,
                                                                      const uint32_t *faces_a,
                                                                      size_t face_count_a,
                                                                      bool flip_a,
                                                                      const struct CadaclysmBlacksmithNurbsCurve *hold,
                                                                      const struct CadaclysmBlacksmithSolid *b,
                                                                      const uint32_t *faces_b,
                                                                      size_t face_count_b,
                                                                      bool flip_b,
                                                                      double tolerance,
                                                                      struct CadaclysmBlacksmithNurbsCurve **rail_a,
                                                                      struct CadaclysmBlacksmithNurbsCurve **rail_b,
                                                                      double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_styled_blend(const struct CadaclysmBlacksmithSolid *a,
                                                                   const uint32_t *faces_a,
                                                                   size_t face_count_a,
                                                                   const struct CadaclysmBlacksmithNurbsCurve *hold_a,
                                                                   const struct CadaclysmBlacksmithSolid *b,
                                                                   const uint32_t *faces_b,
                                                                   size_t face_count_b,
                                                                   const struct CadaclysmBlacksmithNurbsCurve *hold_b,
                                                                   uint32_t level,
                                                                   double bulge,
                                                                   double tolerance,
                                                                   double *error_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_knot_inserted(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                     double t,
                                                                                     uint32_t times);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_knots_refined(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                     const double *knots,
                                                                                     uint32_t count);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_knot_removed(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                    double t,
                                                                                    uint32_t times,
                                                                                    double tolerance,
                                                                                    uint32_t *removed);

bool cadaclysm_blacksmith_nurbs_curve_compatible(const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                 size_t count,
                                                 struct CadaclysmBlacksmithNurbsCurve **out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_reparametrized(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                      double lo,
                                                                                      double hi);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_uniform(const struct CadaclysmBlacksmithNurbsCurve *curve);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_non_rational(const struct CadaclysmBlacksmithNurbsCurve *curve);

bool cadaclysm_blacksmith_nurbs_curve_greville(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                               double *params,
                                               double *xyz);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_periodic(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                bool smooth);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_mean(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                                            const struct CadaclysmBlacksmithNurbsCurve *b,
                                                                            double tolerance);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_lined_up(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                                                const struct CadaclysmBlacksmithNurbsCurve *b,
                                                                                double tolerance);

int32_t cadaclysm_blacksmith_nurbs_curve_directions_match(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                          const struct CadaclysmBlacksmithNurbsCurve *b,
                                                          double tolerance);

int32_t cadaclysm_blacksmith_nurbs_curve_conic_type(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                    double tolerance);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_from_equation(const char *x,
                                                                                     const char *y,
                                                                                     const char *z,
                                                                                     const char *var,
                                                                                     double t0,
                                                                                     double t1,
                                                                                     const char *params_json,
                                                                                     double tolerance,
                                                                                     uint32_t degree,
                                                                                     int32_t closed,
                                                                                     uint32_t max_points,
                                                                                     const double *frame,
                                                                                     double *error_out,
                                                                                     uint32_t *samples_out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_equation(const char *x,
                                                                         const char *y,
                                                                         const char *var,
                                                                         double t0,
                                                                         double t1,
                                                                         const char *params_json,
                                                                         double tolerance,
                                                                         uint32_t degree,
                                                                         int32_t closed,
                                                                         uint32_t max_points,
                                                                         double *error_out);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_from_equation(const char *x,
                                                                                         const char *y,
                                                                                         const char *z,
                                                                                         const char *u_var,
                                                                                         const char *v_var,
                                                                                         double u0,
                                                                                         double u1,
                                                                                         double v0,
                                                                                         double v1,
                                                                                         const char *params_json,
                                                                                         double tolerance,
                                                                                         uint32_t degree,
                                                                                         int32_t closed_u,
                                                                                         int32_t closed_v,
                                                                                         uint32_t max_points,
                                                                                         const double *frame,
                                                                                         double *report);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_from_height(const char *z,
                                                                                       double x0,
                                                                                       double x1,
                                                                                       double y0,
                                                                                       double y1,
                                                                                       const char *params_json,
                                                                                       double tolerance,
                                                                                       uint32_t degree,
                                                                                       uint32_t max_points,
                                                                                       double *report);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_from_equation(const char *x,
                                                                          const char *y,
                                                                          const char *z,
                                                                          const char *u_var,
                                                                          const char *v_var,
                                                                          double u0,
                                                                          double u1,
                                                                          double v0,
                                                                          double v1,
                                                                          const char *params_json,
                                                                          double tolerance,
                                                                          uint32_t degree,
                                                                          int32_t closed_u,
                                                                          int32_t closed_v,
                                                                          uint32_t max_points,
                                                                          const double *frame,
                                                                          double thickness,
                                                                          double *report);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_from_height(const char *z,
                                                                        double x0,
                                                                        double x1,
                                                                        double y0,
                                                                        double y1,
                                                                        const char *params_json,
                                                                        double tolerance,
                                                                        uint32_t degree,
                                                                        uint32_t max_points,
                                                                        double base,
                                                                        double *report);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_from_implicit(const char *f,
                                                                                         const char *params_json,
                                                                                         const double *bounds,
                                                                                         double voxel,
                                                                                         uint32_t max_voxels,
                                                                                         double *report);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_from_implicit(const char *f,
                                                                          const char *params_json,
                                                                          const double *bounds,
                                                                          double voxel,
                                                                          uint32_t max_voxels,
                                                                          uint32_t mode,
                                                                          double *report);

struct CadaclysmBlacksmithTriangleMesh *cadaclysm_blacksmith_triangle_mesh_lattice_infill(const struct CadaclysmBlacksmithSolid *solid,
                                                                                          double wall,
                                                                                          uint32_t lattice,
                                                                                          double cell,
                                                                                          double thickness,
                                                                                          double voxel,
                                                                                          uint32_t max_voxels,
                                                                                          double *report);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_lattice_infill(const struct CadaclysmBlacksmithSolid *solid,
                                                                           double wall,
                                                                           uint32_t lattice,
                                                                           double cell,
                                                                           double thickness,
                                                                           double voxel,
                                                                           uint32_t max_voxels,
                                                                           uint32_t mode,
                                                                           double *report);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sweep_along(const struct CadaclysmBlacksmithNurbsCurve *rail,
                                                                  const struct CadaclysmBlacksmithNurbsCurve *const *sections,
                                                                  size_t count,
                                                                  const struct CadaclysmBlacksmithNurbsCurve *guide,
                                                                  const char *options_json,
                                                                  double tolerance,
                                                                  double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_pipe_along(const struct CadaclysmBlacksmithNurbsCurve *rail,
                                                                 double radius,
                                                                 double thickness,
                                                                 const char *options_json,
                                                                 double tolerance,
                                                                 double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_loft_along(const struct CadaclysmBlacksmithNurbsCurve *const *sections,
                                                                 size_t count,
                                                                 const struct CadaclysmBlacksmithNurbsCurve *const *rails,
                                                                 size_t rail_count,
                                                                 const struct CadaclysmBlacksmithNurbsCurve *centreline,
                                                                 const char *options_json,
                                                                 double tolerance,
                                                                 double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_varsweep(const struct CadaclysmBlacksmithNurbsCurve *path,
                                                               const char *section_json,
                                                               const struct CadaclysmBlacksmithNurbsCurve *const *guides,
                                                               size_t guide_count,
                                                               const char *options_json,
                                                               double tolerance,
                                                               double *error_out);

uint32_t cadaclysm_blacksmith_curve_list_count(const struct CadaclysmBlacksmithCurveList *list);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_curve_list_curve(const struct CadaclysmBlacksmithCurveList *list,
                                                                            uint32_t i);

bool cadaclysm_blacksmith_curve_list_info(const struct CadaclysmBlacksmithCurveList *list,
                                          uint32_t i,
                                          struct CadaclysmBlacksmithCurveInfo *out);

void cadaclysm_blacksmith_curve_list_free(struct CadaclysmBlacksmithCurveList *list);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_spiral(const double *axis,
                                                                              const double *start,
                                                                              double pitch,
                                                                              double turns,
                                                                              double end_radius,
                                                                              double *error_out);

bool cadaclysm_blacksmith_nurbs_curve_length_between(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                     double t0,
                                                     double t1,
                                                     double accuracy,
                                                     struct CadaclysmBlacksmithLength *out);

bool cadaclysm_blacksmith_nurbs_curve_point_at_normalized_length(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                 double f,
                                                                 double accuracy,
                                                                 struct CadaclysmBlacksmithAt *out);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_points_at_normalized_lengths(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                                 const double *f,
                                                                                                 uint32_t n,
                                                                                                 double accuracy);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_divide_equidistant(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                       double distance);

struct CadaclysmBlacksmithSamples *cadaclysm_blacksmith_nurbs_curve_divide_as_contour(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                      const double *from,
                                                                                      const double *to,
                                                                                      double interval);

bool cadaclysm_blacksmith_nurbs_curve_mass(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                           double accuracy,
                                           struct CadaclysmBlacksmithLengthMass *out);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_nurbs_curve_face_isocurves(const struct CadaclysmBlacksmithSolid *solid,
                                                                                     uint32_t face,
                                                                                     bool along_u,
                                                                                     double at,
                                                                                     double tolerance);

uint32_t cadaclysm_blacksmith_face_iso_intervals(const struct CadaclysmBlacksmithSolid *solid,
                                                 uint32_t face,
                                                 bool along_u,
                                                 double at,
                                                 double *out,
                                                 uint32_t capacity);

int32_t cadaclysm_blacksmith_nurbs_curve_is_isoparametric(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                          const struct CadaclysmBlacksmithSolid *solid,
                                                          uint32_t face,
                                                          double tolerance,
                                                          double *at_out);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_nurbs_curve_from_two_views(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                                                     const double *direction_a,
                                                                                     const struct CadaclysmBlacksmithNurbsCurve *b,
                                                                                     const double *direction_b,
                                                                                     double tolerance);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_solid_section_curves(const struct CadaclysmBlacksmithSolid *solid,
                                                                               const double *origin,
                                                                               const double *normal,
                                                                               double tolerance);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_solid_contour_curves(const struct CadaclysmBlacksmithSolid *solid,
                                                                               const double *from,
                                                                               const double *to,
                                                                               double interval,
                                                                               double tolerance);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_nurbs_curve_split(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                            const double *params,
                                                                            size_t count);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_extended_kind(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                     bool at_start,
                                                                                     uint32_t kind,
                                                                                     double radius,
                                                                                     double length,
                                                                                     double parameter,
                                                                                     double *joint_out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_extended_to(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                   bool at_start,
                                                                                   uint32_t kind,
                                                                                   double radius,
                                                                                   const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                                   size_t curve_count,
                                                                                   const struct CadaclysmBlacksmithNurbsSurface *const *surfaces,
                                                                                   size_t surface_count,
                                                                                   const struct CadaclysmBlacksmithSolid *const *solids,
                                                                                   const int32_t *faces,
                                                                                   size_t solid_count,
                                                                                   double max_length,
                                                                                   double tolerance,
                                                                                   double *reached_out,
                                                                                   double *joint_out);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_nurbs_curve_trimmed_by(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                 const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                                 size_t curve_count,
                                                                                 const struct CadaclysmBlacksmithNurbsSurface *const *surfaces,
                                                                                 size_t surface_count,
                                                                                 const struct CadaclysmBlacksmithSolid *const *solids,
                                                                                 const int32_t *faces,
                                                                                 size_t solid_count,
                                                                                 double tolerance,
                                                                                 const double *pick_points,
                                                                                 size_t pick_point_count,
                                                                                 const uint32_t *pick_indices,
                                                                                 size_t pick_index_count,
                                                                                 bool keep);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_nurbs_curve_extended_on_face(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                                        const struct CadaclysmBlacksmithSolid *solid,
                                                                                        uint32_t face,
                                                                                        bool at_start,
                                                                                        uint32_t kind,
                                                                                        double radius,
                                                                                        double length,
                                                                                        double tolerance,
                                                                                        double *joint_out,
                                                                                        double *error_out);

struct CadaclysmBlacksmithCompositeCurve *cadaclysm_blacksmith_composite_curve_new(const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                                   size_t count,
                                                                                   double tolerance);

struct CadaclysmBlacksmithCompositeCurve *cadaclysm_blacksmith_composite_curve_from_edges(const struct CadaclysmBlacksmithSolid *solid,
                                                                                          const uint32_t *edges,
                                                                                          size_t count,
                                                                                          double tolerance);

void cadaclysm_blacksmith_composite_curve_free(struct CadaclysmBlacksmithCompositeCurve *curve);

uint32_t cadaclysm_blacksmith_composite_curve_piece_count(const struct CadaclysmBlacksmithCompositeCurve *curve);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_composite_curve_piece(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                                                 uint32_t i);

bool cadaclysm_blacksmith_composite_curve_piece_range(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                      uint32_t i,
                                                      double *out);

bool cadaclysm_blacksmith_composite_curve_domain(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                 double *out);

bool cadaclysm_blacksmith_composite_curve_is_closed(const struct CadaclysmBlacksmithCompositeCurve *curve);

bool cadaclysm_blacksmith_composite_curve_point(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                double t,
                                                double *out);

bool cadaclysm_blacksmith_composite_curve_derivatives(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                      double t,
                                                      uint32_t order,
                                                      double *out);

bool cadaclysm_blacksmith_composite_curve_length(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                 double accuracy,
                                                 struct CadaclysmBlacksmithLength *out);

int32_t cadaclysm_blacksmith_composite_curve_closest_point(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                           const double *p,
                                                           double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_composite_curve_to_nurbs(const struct CadaclysmBlacksmithCompositeCurve *curve);

struct CadaclysmBlacksmithSweepPath *cadaclysm_blacksmith_sweep_path_along_composite(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                                                     double tolerance);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_composite_curve_projected(const struct CadaclysmBlacksmithCompositeCurve *curve,
                                                                                    const struct CadaclysmBlacksmithSolid *solid,
                                                                                    const uint32_t *faces,
                                                                                    size_t face_count,
                                                                                    uint32_t mode,
                                                                                    const double *vector,
                                                                                    double max_distance,
                                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_by_sheet(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const struct CadaclysmBlacksmithSolid *sheet,
                                                                     bool extend,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_trim_by_sheet(const struct CadaclysmBlacksmithSolid *sheet,
                                                                    const struct CadaclysmBlacksmithSolid *tool,
                                                                    int32_t side,
                                                                    const double *point,
                                                                    bool extend,
                                                                    double tolerance);

bool cadaclysm_blacksmith_mutual_trim(const struct CadaclysmBlacksmithSolid *a,
                                      const struct CadaclysmBlacksmithSolid *b,
                                      int32_t side_a,
                                      const double *point_a,
                                      int32_t side_b,
                                      const double *point_b,
                                      double tolerance,
                                      struct CadaclysmBlacksmithSolid **out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_faces_by_sheet(const struct CadaclysmBlacksmithSolid *solid,
                                                                           const struct CadaclysmBlacksmithSolid *tool,
                                                                           double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_faces_by_plane(const struct CadaclysmBlacksmithSolid *solid,
                                                                           const double *plane,
                                                                           double tolerance);

bool cadaclysm_blacksmith_imprint_bodies(const struct CadaclysmBlacksmithSolid *a,
                                         const struct CadaclysmBlacksmithSolid *b,
                                         double tolerance,
                                         struct CadaclysmBlacksmithSolid **out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_by_curve(const struct CadaclysmBlacksmithSolid *sheet,
                                                                     const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                     const double *direction,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_along_curve(const struct CadaclysmBlacksmithSolid *sheet,
                                                                        const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                        double tolerance);

bool cadaclysm_blacksmith_panel_gap(const struct CadaclysmBlacksmithSolid *sheet,
                                    const struct CadaclysmBlacksmithNurbsCurve *curve,
                                    double gap,
                                    double flange,
                                    double tolerance,
                                    struct CadaclysmBlacksmithSolid **out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_trim_by_curve(const struct CadaclysmBlacksmithSolid *sheet,
                                                                    const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                    const double *direction,
                                                                    bool keep_inside,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_recess(const struct CadaclysmBlacksmithSolid *sheet,
                                                             const struct CadaclysmBlacksmithNurbsCurve *outline,
                                                             double depth,
                                                             double draft,
                                                             double fillet,
                                                             bool pane,
                                                             double tolerance,
                                                             uint32_t *faces_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_mirror_join(const struct CadaclysmBlacksmithSolid *half,
                                                                  const double *plane,
                                                                  double snap,
                                                                  double tolerance,
                                                                  double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_join_sheets(const struct CadaclysmBlacksmithSolid *const *sheets,
                                                                  size_t count,
                                                                  double tolerance,
                                                                  struct CadaclysmBlacksmithJoinReport *report);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_flange(const struct CadaclysmBlacksmithSolid *sheet,
                                                             const uint32_t *edges,
                                                             size_t count,
                                                             const struct CadaclysmBlacksmithNurbsCurve *section,
                                                             double tolerance,
                                                             bool join,
                                                             double *error_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_to(const struct CadaclysmBlacksmithSolid *sheet,
                                                                 const uint32_t *edges,
                                                                 size_t count,
                                                                 const double *direction,
                                                                 const struct CadaclysmBlacksmithSolid *target,
                                                                 double tolerance,
                                                                 bool join,
                                                                 double *error_out);

bool cadaclysm_blacksmith_license_set(const char *text_or_path);

const char *cadaclysm_blacksmith_license_info(void);

uint64_t cadaclysm_blacksmith_license_notice_count(void);

const char *cadaclysm_blacksmith_build_date(void);

const char *cadaclysm_blacksmith_build(void);

struct CadaclysmBlacksmithMesh cadaclysm_blacksmith_mesh(const struct CadaclysmBlacksmithSolid *solid,
                                                         double tolerance);

struct CadaclysmBlacksmithMesh64 cadaclysm_blacksmith_mesh64(const struct CadaclysmBlacksmithSolid *solid,
                                                             double tolerance);

struct CadaclysmBlacksmithFaceTriangles cadaclysm_blacksmith_mesh_face_triangles(const struct CadaclysmBlacksmithSolid *solid,
                                                                                 double tolerance);

struct CadaclysmBlacksmithPolylines cadaclysm_blacksmith_edge_polylines(const struct CadaclysmBlacksmithSolid *solid,
                                                                        double tolerance);

struct CadaclysmBlacksmithTessellation *cadaclysm_blacksmith_tessellation(const struct CadaclysmBlacksmithSolid *solid,
                                                                          double tolerance);

void cadaclysm_blacksmith_tessellation_free(struct CadaclysmBlacksmithTessellation *tessellation);

struct CadaclysmBlacksmithMesh cadaclysm_blacksmith_tessellation_mesh(const struct CadaclysmBlacksmithTessellation *tessellation);

struct CadaclysmBlacksmithMesh64 cadaclysm_blacksmith_tessellation_mesh64(const struct CadaclysmBlacksmithTessellation *tessellation);

struct CadaclysmBlacksmithFaceTriangles cadaclysm_blacksmith_tessellation_face_triangles(const struct CadaclysmBlacksmithTessellation *tessellation);

struct CadaclysmBlacksmithPolylines cadaclysm_blacksmith_tessellation_edge_polylines(const struct CadaclysmBlacksmithTessellation *tessellation);

struct CadaclysmBlacksmithColours cadaclysm_blacksmith_edge_polyline_colours(const struct CadaclysmBlacksmithSolid *solid,
                                                                             double tolerance);

struct CadaclysmBlacksmithColours cadaclysm_blacksmith_gpu_edge_colours(const struct CadaclysmBlacksmithSolid *solid,
                                                                        double tolerance);

struct CadaclysmBlacksmithEdgeNormals cadaclysm_blacksmith_gpu_edge_normals(const struct CadaclysmBlacksmithSolid *solid,
                                                                            double tolerance);

struct CadaclysmBlacksmithPolylines cadaclysm_blacksmith_profile_polylines(const struct CadaclysmBlacksmithProfile *profile,
                                                                           double tolerance);

bool cadaclysm_blacksmith_bounds(const struct CadaclysmBlacksmithSolid *solid,
                                 double tolerance,
                                 double *min,
                                 double *max);

bool cadaclysm_blacksmith_bounds64(const struct CadaclysmBlacksmithSolid *solid,
                                   double tolerance,
                                   double *min,
                                   double *max);

bool cadaclysm_blacksmith_box(const struct CadaclysmBlacksmithSolid *solid,
                              double *min,
                              double *max);

char *cadaclysm_blacksmith_step(const struct CadaclysmBlacksmithSolid *const *solids,
                                size_t count,
                                const char *schema,
                                uint32_t unit);

char *cadaclysm_blacksmith_step_assembly(const struct CadaclysmBlacksmithSolid *const *solids,
                                         const char *const *names,
                                         size_t part_count,
                                         const uint32_t *parts_of,
                                         const double *frames,
                                         size_t placement_count,
                                         const char *schema,
                                         uint32_t unit);

char *cadaclysm_blacksmith_sat_text(const struct CadaclysmBlacksmithSolid *const *solids,
                                    size_t count,
                                    uint32_t unit);

bool cadaclysm_blacksmith_sat(const struct CadaclysmBlacksmithSolid *const *solids,
                              size_t count,
                              const char *path,
                              uint32_t unit);

uint8_t *cadaclysm_blacksmith_3dm_bytes(const struct CadaclysmBlacksmithSolid *const *solids,
                                        size_t count,
                                        uint32_t unit,
                                        size_t *len);

bool cadaclysm_blacksmith_3dm(const struct CadaclysmBlacksmithSolid *const *solids,
                              size_t count,
                              const char *path,
                              uint32_t unit);

void cadaclysm_blacksmith_bytes_free(uint8_t *bytes,
                                     size_t len);

char *cadaclysm_blacksmith_brep_text(const struct CadaclysmBlacksmithSolid *const *solids,
                                     size_t count);

void cadaclysm_blacksmith_svg_options_init(struct CadaclysmBlacksmithSvgOptions *options);

char *cadaclysm_blacksmith_svg_text(const struct CadaclysmBlacksmithSolid *const *solids,
                                    size_t count,
                                    const struct CadaclysmBlacksmithSvgOptions *options);

bool cadaclysm_blacksmith_brep(const struct CadaclysmBlacksmithSolid *const *solids,
                               size_t count,
                               const char *path);

bool cadaclysm_blacksmith_svg(const struct CadaclysmBlacksmithSolid *const *solids,
                              size_t count,
                              const char *path,
                              const struct CadaclysmBlacksmithSvgOptions *options);

char *cadaclysm_blacksmith_drawing_svg_text(const struct CadaclysmBlacksmithSolid *const *solids,
                                            size_t solid_count,
                                            const struct CadaclysmBlacksmithProfile *const *profiles,
                                            size_t profile_count,
                                            const struct CadaclysmBlacksmithSvgOptions *options);

bool cadaclysm_blacksmith_drawing_svg(const struct CadaclysmBlacksmithSolid *const *solids,
                                      size_t solid_count,
                                      const struct CadaclysmBlacksmithProfile *const *profiles,
                                      size_t profile_count,
                                      const char *path,
                                      const struct CadaclysmBlacksmithSvgOptions *options);

double *cadaclysm_blacksmith_silhouette_beziers(const struct CadaclysmBlacksmithSolid *solid,
                                                const struct CadaclysmBlacksmithSvgOptions *options,
                                                uint32_t *count);

void cadaclysm_blacksmith_silhouette_beziers_free(double *data, uint32_t count);

struct CadaclysmBlacksmithGpuSurfaces *cadaclysm_blacksmith_gpu_surfaces(const struct CadaclysmBlacksmithSolid *solid,
                                                                         double tolerance);

void cadaclysm_blacksmith_gpu_surfaces_free(struct CadaclysmBlacksmithGpuSurfaces *surfaces);

void cadaclysm_blacksmith_string_free(char *s);

struct CadaclysmBlacksmithDrawingFile *cadaclysm_blacksmith_drawing_file_read(const uint8_t *bytes,
                                                                              size_t len);

void cadaclysm_blacksmith_drawing_file_free(struct CadaclysmBlacksmithDrawingFile *f);

uint32_t cadaclysm_blacksmith_drawing_file_entity_count(const struct CadaclysmBlacksmithDrawingFile *f);

uint32_t cadaclysm_blacksmith_drawing_file_layer_count(const struct CadaclysmBlacksmithDrawingFile *f);

const char *cadaclysm_blacksmith_drawing_file_layer_name(const struct CadaclysmBlacksmithDrawingFile *f,
                                                         uint32_t i);

uint32_t cadaclysm_blacksmith_drawing_file_skipped_count(const struct CadaclysmBlacksmithDrawingFile *f);

const char *cadaclysm_blacksmith_drawing_file_skipped_name(const struct CadaclysmBlacksmithDrawingFile *f,
                                                           uint32_t i);

uint32_t cadaclysm_blacksmith_drawing_file_skipped_number(const struct CadaclysmBlacksmithDrawingFile *f,
                                                          uint32_t i);

uint32_t cadaclysm_blacksmith_drawing_file_layout_count(const struct CadaclysmBlacksmithDrawingFile *f);

const char *cadaclysm_blacksmith_drawing_file_layout_name(const struct CadaclysmBlacksmithDrawingFile *f,
                                                          uint32_t i);

char *cadaclysm_blacksmith_drawing_file_svg(const struct CadaclysmBlacksmithDrawingFile *f,
                                            const char *layout);

char *cadaclysm_blacksmith_drawing_file_dxf(const struct CadaclysmBlacksmithDrawingFile *f,
                                            const char *layout);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_drawing_file_profiles(const struct CadaclysmBlacksmithDrawingFile *f,
                                                                                  double tolerance);

uint32_t cadaclysm_blacksmith_drawing_file_image_count(const struct CadaclysmBlacksmithDrawingFile *f);

const char *cadaclysm_blacksmith_drawing_file_image_path(const struct CadaclysmBlacksmithDrawingFile *f,
                                                         uint32_t i);

struct CadaclysmBlacksmithPage *cadaclysm_blacksmith_page_new(uint32_t units);

bool cadaclysm_blacksmith_page_add_view(struct CadaclysmBlacksmithPage *page,
                                        const struct CadaclysmBlacksmithHlr *hlr,
                                        double x,
                                        double y,
                                        double scale);

bool cadaclysm_blacksmith_page_add_profile(struct CadaclysmBlacksmithPage *page,
                                           const struct CadaclysmBlacksmithProfile *profile,
                                           const char *layer,
                                           double x,
                                           double y);

bool cadaclysm_blacksmith_page_add_hatch(struct CadaclysmBlacksmithPage *page,
                                         const struct CadaclysmBlacksmithProfile *profile,
                                         const char *layer,
                                         const char *pattern,
                                         double angle,
                                         double scale,
                                         double x,
                                         double y);

bool cadaclysm_blacksmith_page_add_text(struct CadaclysmBlacksmithPage *page,
                                        const char *text,
                                        const char *layer,
                                        double x,
                                        double y,
                                        double height,
                                        double angle,
                                        const char *halign,
                                        const char *valign);

uint32_t cadaclysm_blacksmith_page_entity_count(const struct CadaclysmBlacksmithPage *page);

char *cadaclysm_blacksmith_page_svg_text(const struct CadaclysmBlacksmithPage *page);

char *cadaclysm_blacksmith_page_dxf_text(const struct CadaclysmBlacksmithPage *page);

int32_t cadaclysm_blacksmith_page_add_model_view(struct CadaclysmBlacksmithPage *page,
                                                 const struct CadaclysmBlacksmithSolid *const *solids,
                                                 size_t count,
                                                 const char *options_json);

int32_t cadaclysm_blacksmith_page_add_derived_view(struct CadaclysmBlacksmithPage *page,
                                                   int32_t parent,
                                                   const char *options_json);

int32_t cadaclysm_blacksmith_page_add_view_break(struct CadaclysmBlacksmithPage *page,
                                                 int32_t view,
                                                 const char *options_json);

int32_t cadaclysm_blacksmith_page_add_dimension(struct CadaclysmBlacksmithPage *page,
                                                int32_t view,
                                                const char *options_json);

int32_t cadaclysm_blacksmith_page_add_sketch_dimensions(struct CadaclysmBlacksmithPage *page,
                                                        int32_t view,
                                                        const struct CadaclysmBlacksmithSketch *sketch,
                                                        const char *options_json);

int32_t cadaclysm_blacksmith_page_add_hole_table(struct CadaclysmBlacksmithPage *page,
                                                 int32_t view,
                                                 const char *options_json);

char *cadaclysm_blacksmith_page_info_json(const struct CadaclysmBlacksmithPage *page);

bool cadaclysm_blacksmith_page_set_paper(struct CadaclysmBlacksmithPage *page,
                                         const char *options_json);

bool cadaclysm_blacksmith_page_set_layer(struct CadaclysmBlacksmithPage *page,
                                         const char *options_json);

int32_t cadaclysm_blacksmith_page_add_annotation(struct CadaclysmBlacksmithPage *page,
                                                 int32_t view,
                                                 const char *options_json);

int32_t cadaclysm_blacksmith_page_add_table(struct CadaclysmBlacksmithPage *page,
                                            const char *options_json);

int32_t cadaclysm_blacksmith_page_add_parts_list(struct CadaclysmBlacksmithPage *page,
                                                 const struct CadaclysmBlacksmithAssembly *assembly,
                                                 const char *options_json);

uint8_t *cadaclysm_blacksmith_page_pdf(const struct CadaclysmBlacksmithPage *page, size_t *len);

uint8_t *cadaclysm_blacksmith_pages_pdf(const struct CadaclysmBlacksmithPage *const *pages,
                                        size_t count,
                                        size_t *len);

void cadaclysm_blacksmith_page_free(struct CadaclysmBlacksmithPage *page);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_svg_profiles(const char *text,
                                                                         double tolerance);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_dxf_profiles(const char *text,
                                                                         double tolerance);

struct CadaclysmBlacksmithHatch *cadaclysm_blacksmith_hatch_new(const struct CadaclysmBlacksmithProfile *profile,
                                                                const char *pattern,
                                                                const char *pat,
                                                                double angle,
                                                                double scale,
                                                                const double *frame);

void cadaclysm_blacksmith_hatch_free(struct CadaclysmBlacksmithHatch *hatch);

uint32_t cadaclysm_blacksmith_hatch_segments(const struct CadaclysmBlacksmithHatch *hatch,
                                             double *out);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_hatch_curves_3d(const struct CadaclysmBlacksmithHatch *hatch);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_hatch_explode(const struct CadaclysmBlacksmithHatch *hatch);

struct CadaclysmBlacksmithHatch *cadaclysm_blacksmith_hatch_transform(const struct CadaclysmBlacksmithHatch *hatch,
                                                                      const double *matrix);

bool cadaclysm_blacksmith_hatch_area_properties(const struct CadaclysmBlacksmithHatch *hatch,
                                                double accuracy,
                                                struct CadaclysmBlacksmithAreaProperties *out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_hatch_profile(const struct CadaclysmBlacksmithHatch *hatch);

bool cadaclysm_blacksmith_hatch_frame(const struct CadaclysmBlacksmithHatch *hatch, double *out);

char *cadaclysm_blacksmith_hatch_info(const struct CadaclysmBlacksmithHatch *hatch);

char *cadaclysm_blacksmith_hatch_pattern_pat(const struct CadaclysmBlacksmithHatch *hatch);

char *cadaclysm_blacksmith_hatch_pat_names(const char *pat);

uint32_t cadaclysm_blacksmith_hatch_count_3dm(const uint8_t *bytes, size_t len);

struct CadaclysmBlacksmithHatch *cadaclysm_blacksmith_hatch_read_3dm(const uint8_t *bytes,
                                                                     size_t len,
                                                                     uint32_t index);

bool cadaclysm_blacksmith_page_add_hatch_value(struct CadaclysmBlacksmithPage *page,
                                               const struct CadaclysmBlacksmithHatch *hatch,
                                               const char *layer,
                                               double x,
                                               double y);

uint32_t cadaclysm_blacksmith_sketch_add_region_hatch(struct CadaclysmBlacksmithSketch *sketch,
                                                      double x,
                                                      double y,
                                                      const char *pattern,
                                                      const char *pat,
                                                      double angle,
                                                      double scale);

uint32_t cadaclysm_blacksmith_sketch_add_boundary_hatch(struct CadaclysmBlacksmithSketch *sketch,
                                                        const uint32_t *curves,
                                                        size_t count,
                                                        const char *pattern,
                                                        const char *pat,
                                                        double angle,
                                                        double scale);

uint32_t cadaclysm_blacksmith_sketch_hatch_count(const struct CadaclysmBlacksmithSketch *sketch);

struct CadaclysmBlacksmithHatch *cadaclysm_blacksmith_sketch_hatch(const struct CadaclysmBlacksmithSketch *sketch,
                                                                   uint32_t index,
                                                                   double tolerance);

bool cadaclysm_blacksmith_sketch_remove_hatch(struct CadaclysmBlacksmithSketch *sketch,
                                              uint32_t index);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_edge(const struct CadaclysmBlacksmithSolid *solid,
                                                                 uint32_t edge,
                                                                 const double *fractions,
                                                                 size_t count,
                                                                 double tolerance);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_isoclines(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const double *direction,
                                                                    double angle,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_along_isocline(const struct CadaclysmBlacksmithSolid *solid,
                                                                           const double *direction,
                                                                           double angle,
                                                                           double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_body_draft(const struct CadaclysmBlacksmithSolid *solid,
                                                                 const uint32_t *edges,
                                                                 size_t count,
                                                                 const double *pull,
                                                                 double above,
                                                                 double below,
                                                                 double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_datum(const struct CadaclysmBlacksmithSolid *solid,
                                                                 uint32_t face,
                                                                 const char *label);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_dimension(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const char *type_name,
                                                                     const uint32_t *faces,
                                                                     size_t face_count,
                                                                     const uint32_t *edges,
                                                                     size_t edge_count,
                                                                     size_t origin_count,
                                                                     double value,
                                                                     double lower,
                                                                     double upper);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_tolerance(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const char *type_name,
                                                                     const uint32_t *faces,
                                                                     size_t face_count,
                                                                     const uint32_t *edges,
                                                                     size_t edge_count,
                                                                     double value,
                                                                     const char *datums,
                                                                     const char *modifiers);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_note(const struct CadaclysmBlacksmithSolid *solid,
                                                                const uint32_t *faces,
                                                                size_t face_count,
                                                                const uint32_t *edges,
                                                                size_t edge_count,
                                                                const char *text);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_without_pmi(const struct CadaclysmBlacksmithSolid *solid,
                                                                  uint32_t index);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_pmi_unit(const struct CadaclysmBlacksmithSolid *solid,
                                                                    uint32_t index,
                                                                    const char *area,
                                                                    double size,
                                                                    double second);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_pmi_item(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const char *kind,
                                                                    const char *type_name,
                                                                    const char *name,
                                                                    const char *label,
                                                                    const char *text,
                                                                    double value,
                                                                    double lower,
                                                                    double upper,
                                                                    const char *fit,
                                                                    const char *modifiers,
                                                                    const char *datums,
                                                                    const uint32_t *targets,
                                                                    size_t target_count);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_with_pmi_view(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const char *name,
                                                                    const double *camera,
                                                                    bool perspective,
                                                                    const double *planes,
                                                                    size_t plane_count,
                                                                    const uint32_t *items,
                                                                    size_t item_count);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_without_pmi_view(const struct CadaclysmBlacksmithSolid *solid,
                                                                       uint32_t index);

uint32_t cadaclysm_blacksmith_pmi_count(const struct CadaclysmBlacksmithSolid *solid);

int32_t cadaclysm_blacksmith_pmi_kind(const struct CadaclysmBlacksmithSolid *solid, uint32_t item);

const char *cadaclysm_blacksmith_pmi_kind_name(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t item);

const char *cadaclysm_blacksmith_pmi_type(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t item);

const char *cadaclysm_blacksmith_pmi_name(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t item);

const char *cadaclysm_blacksmith_pmi_label(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t item);

const char *cadaclysm_blacksmith_pmi_text(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t item);

const char *cadaclysm_blacksmith_pmi_callout(const struct CadaclysmBlacksmithSolid *solid,
                                             uint32_t item);

double cadaclysm_blacksmith_pmi_value(const struct CadaclysmBlacksmithSolid *solid, uint32_t item);

double cadaclysm_blacksmith_pmi_lower(const struct CadaclysmBlacksmithSolid *solid, uint32_t item);

double cadaclysm_blacksmith_pmi_upper(const struct CadaclysmBlacksmithSolid *solid, uint32_t item);

const char *cadaclysm_blacksmith_pmi_fit(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t item);

double cadaclysm_blacksmith_pmi_unit_size(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t item);

double cadaclysm_blacksmith_pmi_unit_second_size(const struct CadaclysmBlacksmithSolid *solid,
                                                 uint32_t item);

const char *cadaclysm_blacksmith_pmi_unit_area(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t item);

uint32_t cadaclysm_blacksmith_pmi_modifier_count(const struct CadaclysmBlacksmithSolid *solid,
                                                 uint32_t item);

const char *cadaclysm_blacksmith_pmi_modifier(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t item,
                                              uint32_t modifier);

uint32_t cadaclysm_blacksmith_pmi_datum_count(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t item);

const char *cadaclysm_blacksmith_pmi_datum_label(const struct CadaclysmBlacksmithSolid *solid,
                                                 uint32_t item,
                                                 uint32_t datum);

const char *cadaclysm_blacksmith_pmi_datum_modifiers(const struct CadaclysmBlacksmithSolid *solid,
                                                     uint32_t item,
                                                     uint32_t datum);

uint32_t cadaclysm_blacksmith_pmi_target_count(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t item);

bool cadaclysm_blacksmith_pmi_target(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t item,
                                     uint32_t target,
                                     uint32_t *element_kind,
                                     uint32_t *index,
                                     uint32_t *side);

uint32_t cadaclysm_blacksmith_pmi_view_count(const struct CadaclysmBlacksmithSolid *solid);

const char *cadaclysm_blacksmith_pmi_view_name(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t view_index);

bool cadaclysm_blacksmith_pmi_view_camera(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t view_index,
                                          double *out);

int32_t cadaclysm_blacksmith_pmi_view_perspective(const struct CadaclysmBlacksmithSolid *solid,
                                                  uint32_t view_index);

uint32_t cadaclysm_blacksmith_pmi_view_item_count(const struct CadaclysmBlacksmithSolid *solid,
                                                  uint32_t view_index);

uint32_t cadaclysm_blacksmith_pmi_view_item(const struct CadaclysmBlacksmithSolid *solid,
                                            uint32_t view_index,
                                            uint32_t item);

uint32_t cadaclysm_blacksmith_pmi_view_clip_plane_count(const struct CadaclysmBlacksmithSolid *solid,
                                                        uint32_t view_index);

bool cadaclysm_blacksmith_pmi_view_clip_plane(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t view_index,
                                              uint32_t plane,
                                              double *out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_rect(double w, double h);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_circle(double r);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_slot(double cx,
                                                                     double cy,
                                                                     double length,
                                                                     double r);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_coil_section(uint32_t kind,
                                                                             double size,
                                                                             double diameter,
                                                                             uint32_t placement);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_polygon(const double *xy,
                                                                        size_t count);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_regular_polygon(double cx,
                                                                                double cy,
                                                                                double radius,
                                                                                uint32_t sides,
                                                                                double angle);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_circumscribed_polygon(double cx,
                                                                                      double cy,
                                                                                      double radius,
                                                                                      uint32_t sides,
                                                                                      double angle);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_star(double cx,
                                                                     double cy,
                                                                     double outer,
                                                                     double inner,
                                                                     uint32_t points,
                                                                     double angle);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_spline(const double *xy,
                                                                       size_t count,
                                                                       uint32_t degree,
                                                                       const double *weights,
                                                                       bool closed);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_round(const struct CadaclysmBlacksmithProfile *profile,
                                                                      double radius,
                                                                      const uint32_t *corners,
                                                                      size_t count,
                                                                      bool open);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_chain(const struct CadaclysmBlacksmithProfile *const *pieces,
                                                                      size_t count,
                                                                      double tolerance);

uint32_t cadaclysm_blacksmith_profile_piece_count(const struct CadaclysmBlacksmithProfile *profile,
                                                  const struct CadaclysmBlacksmithProfile *const *cutters,
                                                  size_t count,
                                                  double tolerance);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_piece(const struct CadaclysmBlacksmithProfile *profile,
                                                                      const struct CadaclysmBlacksmithProfile *const *cutters,
                                                                      size_t count,
                                                                      uint32_t index,
                                                                      double tolerance);

uint32_t cadaclysm_blacksmith_profile_trim_count(const struct CadaclysmBlacksmithProfile *profile,
                                                 const struct CadaclysmBlacksmithProfile *const *cutters,
                                                 size_t count,
                                                 uint32_t piece,
                                                 double tolerance);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_trim_chain(const struct CadaclysmBlacksmithProfile *profile,
                                                                           const struct CadaclysmBlacksmithProfile *const *cutters,
                                                                           size_t count,
                                                                           uint32_t piece,
                                                                           uint32_t index,
                                                                           double tolerance);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_from_loops(const struct CadaclysmBlacksmithProfile *const *loops,
                                                                           size_t count);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_close_loop(const struct CadaclysmBlacksmithProfile *profile);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_from_pieces(const char *json,
                                                                            bool closed,
                                                                            double tolerance);

char *cadaclysm_blacksmith_profile_pieces_json(const struct CadaclysmBlacksmithProfile *profile);

char *cadaclysm_blacksmith_profile_fillet_corner(const struct CadaclysmBlacksmithProfile *a,
                                                 const struct CadaclysmBlacksmithProfile *b,
                                                 double radius,
                                                 double tolerance);

bool cadaclysm_blacksmith_profile_bounds(const struct CadaclysmBlacksmithProfile *profile,
                                         double *out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_reversed(const struct CadaclysmBlacksmithProfile *profile);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_polyline(const double *xy,
                                                                         size_t count,
                                                                         bool closed);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_arc(double cx,
                                                                    double cy,
                                                                    double r,
                                                                    double a0,
                                                                    double a1);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_arc_through(double x0,
                                                                            double y0,
                                                                            double xm,
                                                                            double ym,
                                                                            double x1,
                                                                            double y1);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_ellipse(double cx,
                                                                        double cy,
                                                                        double rx,
                                                                        double ry);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_from_beziers(const double *beziers,
                                                                             size_t count,
                                                                             bool recognise);

uint32_t cadaclysm_blacksmith_profile_bezier_count(const struct CadaclysmBlacksmithProfile *profile);

bool cadaclysm_blacksmith_profile_beziers(const struct CadaclysmBlacksmithProfile *profile,
                                          const double *frame,
                                          double *out);

bool cadaclysm_blacksmith_profile_bezier_segments(const struct CadaclysmBlacksmithProfile *profile,
                                                  uint32_t *out);

bool cadaclysm_blacksmith_profile_loops(const struct CadaclysmBlacksmithProfile *const *pieces,
                                        size_t count,
                                        double tolerance,
                                        uint32_t *out);

bool cadaclysm_blacksmith_profile_chain_order(const struct CadaclysmBlacksmithProfile *const *pieces,
                                              size_t count,
                                              double tolerance,
                                              uint32_t *out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_coloured(const struct CadaclysmBlacksmithProfile *profile,
                                                                         double r,
                                                                         double g,
                                                                         double b);

bool cadaclysm_blacksmith_profile_colour(const struct CadaclysmBlacksmithProfile *profile,
                                         double *out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_with_hole(const struct CadaclysmBlacksmithProfile *outer,
                                                                          const struct CadaclysmBlacksmithProfile *hole);

struct CadaclysmBlacksmithPath *cadaclysm_blacksmith_path_begin(double x, double y);

bool cadaclysm_blacksmith_path_line_to(struct CadaclysmBlacksmithPath *p, double x, double y);

bool cadaclysm_blacksmith_path_arc_to(struct CadaclysmBlacksmithPath *p,
                                      double x,
                                      double y,
                                      double cx,
                                      double cy,
                                      bool ccw);

bool cadaclysm_blacksmith_path_bezier_to(struct CadaclysmBlacksmithPath *p,
                                         double c1x,
                                         double c1y,
                                         double c2x,
                                         double c2y,
                                         double x,
                                         double y);

bool cadaclysm_blacksmith_path_conic_to(struct CadaclysmBlacksmithPath *p,
                                        double x,
                                        double y,
                                        double cx,
                                        double cy,
                                        double weight);

bool cadaclysm_blacksmith_path_parabola_by_vertex(struct CadaclysmBlacksmithPath *p,
                                                  double x,
                                                  double y,
                                                  double vx,
                                                  double vy);

bool cadaclysm_blacksmith_path_parabola_by_focus(struct CadaclysmBlacksmithPath *p,
                                                 double x,
                                                 double y,
                                                 double fx,
                                                 double fy);

struct CadaclysmBlacksmithPath *cadaclysm_blacksmith_path_parabola(double vx,
                                                                   double vy,
                                                                   double ax,
                                                                   double ay,
                                                                   double focal,
                                                                   double from,
                                                                   double to);

bool cadaclysm_blacksmith_path_nurbs_to(struct CadaclysmBlacksmithPath *p,
                                        const double *control_xy,
                                        size_t control_count,
                                        const double *weights,
                                        const double *knots,
                                        size_t knot_count,
                                        uint32_t degree);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_path_end(struct CadaclysmBlacksmithPath *p);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_path_end_open(struct CadaclysmBlacksmithPath *p);

void cadaclysm_blacksmith_path_free(struct CadaclysmBlacksmithPath *p);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_text(const char *text,
                                                                         double size,
                                                                         const char *font,
                                                                         const uint8_t *font_bytes,
                                                                         size_t font_len,
                                                                         const char *halign,
                                                                         const char *valign,
                                                                         double spacing,
                                                                         const char *direction);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_common(const struct CadaclysmBlacksmithProfile *a,
                                                                           const struct CadaclysmBlacksmithProfile *b,
                                                                           double tolerance);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_to_arcs(const struct CadaclysmBlacksmithProfile *p,
                                                                        double tolerance);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_offset(const struct CadaclysmBlacksmithProfile *p,
                                                                           double distance,
                                                                           double tolerance);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_solid_section(const struct CadaclysmBlacksmithSolid *s,
                                                                          double z,
                                                                          double tolerance);

uint32_t cadaclysm_blacksmith_profile_list_count(const struct CadaclysmBlacksmithProfileList *list);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_list_get(const struct CadaclysmBlacksmithProfileList *list,
                                                                         uint32_t i);

void cadaclysm_blacksmith_profile_list_free(struct CadaclysmBlacksmithProfileList *list);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_union(const struct CadaclysmBlacksmithProfile *a,
                                                                          const struct CadaclysmBlacksmithProfile *b,
                                                                          double tolerance);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_difference(const struct CadaclysmBlacksmithProfile *a,
                                                                               const struct CadaclysmBlacksmithProfile *b,
                                                                               double tolerance);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_regions(const struct CadaclysmBlacksmithProfile *const *profiles,
                                                                            size_t count,
                                                                            double tolerance);

int32_t cadaclysm_blacksmith_profile_contains(const struct CadaclysmBlacksmithProfile *p,
                                              double x,
                                              double y,
                                              double tolerance);

int32_t cadaclysm_blacksmith_profile_relationship(const struct CadaclysmBlacksmithProfile *a,
                                                  const struct CadaclysmBlacksmithProfile *b,
                                                  double tolerance);

bool cadaclysm_blacksmith_profile_deviation(const struct CadaclysmBlacksmithProfile *a,
                                            const struct CadaclysmBlacksmithProfile *b,
                                            double tolerance,
                                            double *out10);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_offset_corner(const struct CadaclysmBlacksmithProfile *p,
                                                                                  double distance,
                                                                                  double tolerance,
                                                                                  uint32_t corner);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_offset_open(const struct CadaclysmBlacksmithProfile *p,
                                                                                double distance,
                                                                                double tolerance,
                                                                                uint32_t corner,
                                                                                uint32_t end);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_reduce_segments(const struct CadaclysmBlacksmithProfile *p,
                                                                                double tolerance,
                                                                                bool open);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_merge_colinear(const struct CadaclysmBlacksmithProfile *p,
                                                                               double angle_tolerance,
                                                                               bool open,
                                                                               bool include_seam);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_profile_break_at_kinks(const struct CadaclysmBlacksmithProfile *p,
                                                                                   double angle,
                                                                                   bool open);

int32_t cadaclysm_blacksmith_profile_is_convex(const struct CadaclysmBlacksmithProfile *p,
                                               bool strict);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_make_closed(const struct CadaclysmBlacksmithProfile *p,
                                                                            double tolerance);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_with_seam(const struct CadaclysmBlacksmithProfile *p,
                                                                          double x,
                                                                          double y);

uint32_t cadaclysm_blacksmith_face_count(const struct CadaclysmBlacksmithSolid *solid);

bool cadaclysm_blacksmith_face_frame(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t face,
                                     double *out);

bool cadaclysm_blacksmith_face_ref(const struct CadaclysmBlacksmithSolid *solid,
                                   uint32_t face,
                                   double *out);

int32_t cadaclysm_blacksmith_find_face(const struct CadaclysmBlacksmithSolid *solid,
                                       const double *face_ref,
                                       int32_t hint,
                                       double tolerance);

bool cadaclysm_blacksmith_edge_ref(const struct CadaclysmBlacksmithSolid *solid,
                                   uint32_t edge,
                                   double *out);

int32_t cadaclysm_blacksmith_find_edge(const struct CadaclysmBlacksmithSolid *solid,
                                       const double *edge_ref,
                                       double tolerance);

uint32_t cadaclysm_blacksmith_vertex_count(const struct CadaclysmBlacksmithSolid *solid);

bool cadaclysm_blacksmith_vertex_ref(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t vertex,
                                     double *out);

int32_t cadaclysm_blacksmith_find_vertex(const struct CadaclysmBlacksmithSolid *solid,
                                         const double *vertex_ref,
                                         double tolerance);

bool cadaclysm_blacksmith_colour(const struct CadaclysmBlacksmithSolid *solid,
                                 uint32_t face,
                                 double *out);

bool cadaclysm_blacksmith_edge_colour(const struct CadaclysmBlacksmithSolid *solid,
                                      uint32_t edge,
                                      double *out);

const char *cadaclysm_blacksmith_face_kind(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t face);

uint32_t cadaclysm_blacksmith_edge_count(const struct CadaclysmBlacksmithSolid *solid);

bool cadaclysm_blacksmith_edge(const struct CadaclysmBlacksmithSolid *solid,
                               uint32_t i,
                               struct CadaclysmBlacksmithEdge *out);

bool cadaclysm_blacksmith_edge_curve(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t i,
                                     struct CadaclysmBlacksmithCurve *out);

uint32_t cadaclysm_blacksmith_leaked_edges(const struct CadaclysmBlacksmithSolid *solid,
                                           double tolerance);

uint32_t cadaclysm_blacksmith_unpaired_edges(const struct CadaclysmBlacksmithSolid *solid,
                                             double tolerance);

bool cadaclysm_blacksmith_manifold(const struct CadaclysmBlacksmithSolid *solid, uint32_t *out);

int32_t cadaclysm_blacksmith_query_faces(const struct CadaclysmBlacksmithSolid *solid,
                                         const char *query,
                                         uint32_t *out);

int32_t cadaclysm_blacksmith_query_edges(const struct CadaclysmBlacksmithSolid *solid,
                                         const char *query,
                                         uint32_t *out);

int32_t cadaclysm_blacksmith_query_vertices(const struct CadaclysmBlacksmithSolid *solid,
                                            const char *query,
                                            uint32_t *out);

bool cadaclysm_blacksmith_face_area_properties(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t face,
                                               double accuracy,
                                               double *out);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_from_rings(const double *xy,
                                                                                  const uint32_t *ring_sizes,
                                                                                  uint32_t ring_count,
                                                                                  const uint32_t *polygon_rings,
                                                                                  uint32_t polygon_count);

void cadaclysm_blacksmith_polygon_set_free(struct CadaclysmBlacksmithPolygonSet *set);

bool cadaclysm_blacksmith_polygon_set_view(const struct CadaclysmBlacksmithPolygonSet *set,
                                           struct CadaclysmBlacksmithPolygonSetView *out);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_clean(const struct CadaclysmBlacksmithPolygonSet *set);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_union(const struct CadaclysmBlacksmithPolygonSet *a,
                                                                             const struct CadaclysmBlacksmithPolygonSet *b);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_intersection(const struct CadaclysmBlacksmithPolygonSet *a,
                                                                                    const struct CadaclysmBlacksmithPolygonSet *b);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_difference(const struct CadaclysmBlacksmithPolygonSet *a,
                                                                                  const struct CadaclysmBlacksmithPolygonSet *b);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_symmetric_difference(const struct CadaclysmBlacksmithPolygonSet *a,
                                                                                            const struct CadaclysmBlacksmithPolygonSet *b);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_union_all(const struct CadaclysmBlacksmithPolygonSet *const *sets,
                                                                                 uint32_t count);

double cadaclysm_blacksmith_polygon_set_intersection_area(const struct CadaclysmBlacksmithPolygonSet *a,
                                                          const struct CadaclysmBlacksmithPolygonSet *b);

double cadaclysm_blacksmith_polygon_set_difference_area(const struct CadaclysmBlacksmithPolygonSet *a,
                                                        const struct CadaclysmBlacksmithPolygonSet *b);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_buffer(const struct CadaclysmBlacksmithPolygonSet *set,
                                                                              double distance,
                                                                              uint32_t quad_segs,
                                                                              uint32_t join,
                                                                              double mitre_limit);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_buffer_polyline(const double *xy,
                                                                                       uint32_t point_count,
                                                                                       double distance,
                                                                                       uint32_t quad_segs,
                                                                                       uint32_t join,
                                                                                       double mitre_limit,
                                                                                       uint32_t cap);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_polygon_set_transform(const struct CadaclysmBlacksmithPolygonSet *set,
                                                                                 const double *m);

double cadaclysm_blacksmith_polygon_set_area(const struct CadaclysmBlacksmithPolygonSet *set);

double cadaclysm_blacksmith_polygon_set_perimeter(const struct CadaclysmBlacksmithPolygonSet *set);

bool cadaclysm_blacksmith_polygon_set_bounds(const struct CadaclysmBlacksmithPolygonSet *set,
                                             double *out);

bool cadaclysm_blacksmith_polygon_set_centroid(const struct CadaclysmBlacksmithPolygonSet *set,
                                               double *out);

bool cadaclysm_blacksmith_polygon_set_locate(const struct CadaclysmBlacksmithPolygonSet *set,
                                             const double *xy,
                                             uint32_t point_count,
                                             int32_t *out);

int32_t cadaclysm_blacksmith_polygon_set_contains(const struct CadaclysmBlacksmithPolygonSet *a,
                                                  const struct CadaclysmBlacksmithPolygonSet *b);

int32_t cadaclysm_blacksmith_polygon_set_intersects(const struct CadaclysmBlacksmithPolygonSet *a,
                                                    const struct CadaclysmBlacksmithPolygonSet *b);

int32_t cadaclysm_blacksmith_polygon_set_contains_polyline(const struct CadaclysmBlacksmithPolygonSet *set,
                                                           const double *xy,
                                                           uint32_t point_count);

int32_t cadaclysm_blacksmith_polygon_set_intersects_polyline(const struct CadaclysmBlacksmithPolygonSet *set,
                                                             const double *xy,
                                                             uint32_t point_count);

double cadaclysm_blacksmith_polygon_set_distance(const struct CadaclysmBlacksmithPolygonSet *a,
                                                 const struct CadaclysmBlacksmithPolygonSet *b);

double cadaclysm_blacksmith_polygon_set_distance_to_polyline(const struct CadaclysmBlacksmithPolygonSet *set,
                                                             const double *xy,
                                                             uint32_t point_count);

double cadaclysm_blacksmith_polygon_set_boundary_distance(const struct CadaclysmBlacksmithPolygonSet *set,
                                                          double x,
                                                          double y);

struct CadaclysmBlacksmithPolygonSetLines *cadaclysm_blacksmith_polygon_set_clip_polyline(const struct CadaclysmBlacksmithPolygonSet *set,
                                                                                          const double *xy,
                                                                                          uint32_t point_count);

bool cadaclysm_blacksmith_polygon_set_lines_view(const struct CadaclysmBlacksmithPolygonSetLines *lines,
                                                 struct CadaclysmBlacksmithPolygonSetLinesView *out);

struct CadaclysmBlacksmithPolygonSet *cadaclysm_blacksmith_profile_polygon_set(const struct CadaclysmBlacksmithProfile *profile,
                                                                               double tolerance);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_polygon_set_profiles(const struct CadaclysmBlacksmithPolygonSet *set);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_polygon_set_profiles_arcs(const struct CadaclysmBlacksmithPolygonSet *set,
                                                                                      double arc_tolerance);

void cadaclysm_blacksmith_polygon_set_lines_free(struct CadaclysmBlacksmithPolygonSetLines *lines);

struct CadaclysmBlacksmithRTree *cadaclysm_blacksmith_rtree_new(void);

struct CadaclysmBlacksmithRTree *cadaclysm_blacksmith_rtree_from_boxes(const uint32_t *ids,
                                                                       const double *boxes,
                                                                       uint32_t n);

struct CadaclysmBlacksmithRTree *cadaclysm_blacksmith_rtree_from_points(const double *xyz,
                                                                        uint32_t n);

struct CadaclysmBlacksmithRTree *cadaclysm_blacksmith_rtree_from_triangles(const double *xyz,
                                                                           uint32_t n_points,
                                                                           const uint32_t *indices,
                                                                           uint32_t n_triangles);

struct CadaclysmBlacksmithRTree *cadaclysm_blacksmith_solid_face_tree(const struct CadaclysmBlacksmithSolid *solid);

bool cadaclysm_blacksmith_rtree_insert(struct CadaclysmBlacksmithRTree *tree,
                                       uint32_t id,
                                       const double *box_);

bool cadaclysm_blacksmith_rtree_insert_point(struct CadaclysmBlacksmithRTree *tree,
                                             uint32_t id,
                                             const double *p);

bool cadaclysm_blacksmith_rtree_remove(struct CadaclysmBlacksmithRTree *tree,
                                       uint32_t id,
                                       const double *box_);

uint32_t cadaclysm_blacksmith_rtree_count(const struct CadaclysmBlacksmithRTree *tree);

bool cadaclysm_blacksmith_rtree_bounds(const struct CadaclysmBlacksmithRTree *tree, double *out);

void cadaclysm_blacksmith_rtree_free(struct CadaclysmBlacksmithRTree *tree);

struct CadaclysmBlacksmithRTreeHits *cadaclysm_blacksmith_rtree_search(const struct CadaclysmBlacksmithRTree *tree,
                                                                       const double *box_);

struct CadaclysmBlacksmithRTreeHits *cadaclysm_blacksmith_rtree_within(const struct CadaclysmBlacksmithRTree *tree,
                                                                       const double *p,
                                                                       double r);

struct CadaclysmBlacksmithRTreeHits *cadaclysm_blacksmith_rtree_nearest(const struct CadaclysmBlacksmithRTree *tree,
                                                                        const double *p,
                                                                        uint32_t k);

struct CadaclysmBlacksmithRTreeHits *cadaclysm_blacksmith_rtree_ray(const struct CadaclysmBlacksmithRTree *tree,
                                                                    const double *origin,
                                                                    const double *direction,
                                                                    double max_t);

uint32_t cadaclysm_blacksmith_rtree_hits_count(const struct CadaclysmBlacksmithRTreeHits *hits);

bool cadaclysm_blacksmith_rtree_hits_at(const struct CadaclysmBlacksmithRTreeHits *hits,
                                        uint32_t i,
                                        struct CadaclysmBlacksmithRTreeHit *out);

void cadaclysm_blacksmith_rtree_hits_free(struct CadaclysmBlacksmithRTreeHits *hits);

struct CadaclysmBlacksmithRTreePairs *cadaclysm_blacksmith_rtree_overlaps(const struct CadaclysmBlacksmithRTree *a,
                                                                          const struct CadaclysmBlacksmithRTree *b,
                                                                          double slack);

struct CadaclysmBlacksmithRTreePairs *cadaclysm_blacksmith_rtree_self_overlaps(const struct CadaclysmBlacksmithRTree *tree,
                                                                               double slack);

uint32_t cadaclysm_blacksmith_rtree_pairs_count(const struct CadaclysmBlacksmithRTreePairs *pairs);

bool cadaclysm_blacksmith_rtree_pairs_at(const struct CadaclysmBlacksmithRTreePairs *pairs,
                                         uint32_t i,
                                         struct CadaclysmBlacksmithRTreePair *out);

void cadaclysm_blacksmith_rtree_pairs_free(struct CadaclysmBlacksmithRTreePairs *pairs);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_restrict_bsplines(const struct CadaclysmBlacksmithSolid *solid,
                                                                              uint32_t max_degree,
                                                                              uint32_t max_segments,
                                                                              uint32_t continuity,
                                                                              double tolerance,
                                                                              double *report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_convert_to_revolution(const struct CadaclysmBlacksmithSolid *solid,
                                                                                  uint32_t *converted_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_process(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const char *steps,
                                                                    char **report_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_purge_placement(const struct CadaclysmBlacksmithSolid *solid,
                                                                            const double *matrix,
                                                                            double *rigid_out,
                                                                            uint32_t *inexact_out);

bool cadaclysm_blacksmith_sheet_rule_default(double thickness,
                                             struct CadaclysmBlacksmithSheetRule *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_base(const struct CadaclysmBlacksmithProfile *profile,
                                                                 const double *frame,
                                                                 const struct CadaclysmBlacksmithSheetRule *rule,
                                                                 double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_contour(const double *path,
                                                                    size_t point_count,
                                                                    const double *frame,
                                                                    double width,
                                                                    const struct CadaclysmBlacksmithSheetRule *rule,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_lofted_flange(const double *a,
                                                                          size_t a_count,
                                                                          const double *b,
                                                                          size_t b_count,
                                                                          const struct CadaclysmBlacksmithSheetRule *rule,
                                                                          double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_flange(const struct CadaclysmBlacksmithSolid *solid,
                                                                   const uint32_t *edges,
                                                                   size_t count,
                                                                   double angle,
                                                                   double length,
                                                                   const double *offsets,
                                                                   const struct CadaclysmBlacksmithSheetRule *rule,
                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_hem(const struct CadaclysmBlacksmithSolid *solid,
                                                                const uint32_t *edges,
                                                                size_t count,
                                                                uint32_t kind,
                                                                double length,
                                                                double gap,
                                                                double angle,
                                                                const struct CadaclysmBlacksmithSheetRule *rule,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_fold(const struct CadaclysmBlacksmithSolid *solid,
                                                                 uint32_t face,
                                                                 const double *line,
                                                                 double angle,
                                                                 const struct CadaclysmBlacksmithSheetRule *rule,
                                                                 double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_rip(const struct CadaclysmBlacksmithSolid *solid,
                                                                const uint32_t *edges,
                                                                size_t count,
                                                                double gap,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_convert(const struct CadaclysmBlacksmithSolid *solid,
                                                                    uint32_t fixed_face,
                                                                    const struct CadaclysmBlacksmithSheetRule *rule,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_corner_relief(const struct CadaclysmBlacksmithSolid *solid,
                                                                          const struct CadaclysmBlacksmithSheetRule *rule,
                                                                          double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_rip_points(const struct CadaclysmBlacksmithSolid *solid,
                                                                       uint32_t face,
                                                                       const double *points,
                                                                       double gap,
                                                                       double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_rip_face(const struct CadaclysmBlacksmithSolid *solid,
                                                                     uint32_t face,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_join(const struct CadaclysmBlacksmithSolid *solid,
                                                                 uint32_t edge_a,
                                                                 uint32_t edge_b,
                                                                 const struct CadaclysmBlacksmithSheetRule *rule,
                                                                 double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_fillet(const struct CadaclysmBlacksmithSolid *solid,
                                                                   const uint32_t *edges,
                                                                   size_t count,
                                                                   double radius,
                                                                   const struct CadaclysmBlacksmithSheetRule *rule,
                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_chamfer(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const uint32_t *edges,
                                                                    size_t count,
                                                                    double distance,
                                                                    const struct CadaclysmBlacksmithSheetRule *rule,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_jog(const struct CadaclysmBlacksmithSolid *solid,
                                                                uint32_t face,
                                                                const double *line,
                                                                double offset,
                                                                double angle,
                                                                uint32_t dimension,
                                                                bool fixed_length,
                                                                const struct CadaclysmBlacksmithSheetRule *rule,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_close_corners(const struct CadaclysmBlacksmithSolid *solid,
                                                                          const uint32_t *faces,
                                                                          size_t count,
                                                                          uint32_t closure,
                                                                          double gap,
                                                                          const struct CadaclysmBlacksmithSheetRule *rule,
                                                                          double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_form(const struct CadaclysmBlacksmithSolid *solid,
                                                                 uint32_t face,
                                                                 const double *point,
                                                                 const double *direction,
                                                                 uint32_t kind,
                                                                 double length,
                                                                 double width,
                                                                 double depth,
                                                                 double radius,
                                                                 const struct CadaclysmBlacksmithSheetRule *rule,
                                                                 double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_gusset(const struct CadaclysmBlacksmithSolid *solid,
                                                                   uint32_t face,
                                                                   double at,
                                                                   double width,
                                                                   double depth,
                                                                   double draft,
                                                                   bool rounded,
                                                                   uint32_t count,
                                                                   double spacing,
                                                                   const struct CadaclysmBlacksmithSheetRule *rule,
                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sheet_punch(const struct CadaclysmBlacksmithSolid *solid,
                                                                  uint32_t face,
                                                                  const struct CadaclysmBlacksmithSolid *tool,
                                                                  const uint32_t *removal,
                                                                  size_t count,
                                                                  const struct CadaclysmBlacksmithSheetRule *rule,
                                                                  double tolerance);

bool cadaclysm_blacksmith_is_sheet_metal(const struct CadaclysmBlacksmithSolid *solid,
                                         double tolerance);

int32_t cadaclysm_blacksmith_sheet_bend_faces(const struct CadaclysmBlacksmithSolid *solid,
                                              double tolerance,
                                              uint32_t *out);

bool cadaclysm_blacksmith_sheet_info(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t fixed_face,
                                     double tolerance,
                                     struct CadaclysmBlacksmithSheetInfo *out);

int32_t cadaclysm_blacksmith_sheet_bends(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t fixed_face,
                                         double tolerance,
                                         struct CadaclysmBlacksmithBendInfo *out);

struct CadaclysmBlacksmithFlatPattern *cadaclysm_blacksmith_flat_pattern(const struct CadaclysmBlacksmithSolid *solid,
                                                                         uint32_t fixed_face,
                                                                         const struct CadaclysmBlacksmithSheetRule *rule,
                                                                         double tolerance);

struct CadaclysmBlacksmithFlatPattern *cadaclysm_blacksmith_flat_pattern_with(const struct CadaclysmBlacksmithSolid *solid,
                                                                              uint32_t fixed_face,
                                                                              const struct CadaclysmBlacksmithSheetRule *rule,
                                                                              const char *bend_table,
                                                                              const struct CadaclysmBlacksmithBendOverride *overrides,
                                                                              size_t count,
                                                                              double tolerance);

int32_t cadaclysm_blacksmith_bend_table_kind(const char *table);

bool cadaclysm_blacksmith_bend_table_lookup(const char *table,
                                            double thickness,
                                            double radius,
                                            double angle,
                                            double *out);

int32_t cadaclysm_blacksmith_gauge_count(const char *table);

char *cadaclysm_blacksmith_gauge_name(const char *table, uint32_t index);

bool cadaclysm_blacksmith_gauge_rule(const char *table,
                                     const char *gauge,
                                     struct CadaclysmBlacksmithSheetRule *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_flat_pattern_body(const struct CadaclysmBlacksmithFlatPattern *fp);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_flat_pattern_formed_body(const struct CadaclysmBlacksmithFlatPattern *fp,
                                                                               const uint32_t *forms,
                                                                               size_t count,
                                                                               double tolerance);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_flat_pattern_profile(const struct CadaclysmBlacksmithFlatPattern *fp);

bool cadaclysm_blacksmith_flat_pattern_frame(const struct CadaclysmBlacksmithFlatPattern *fp,
                                             double *out);

uint32_t cadaclysm_blacksmith_flat_pattern_bend_count(const struct CadaclysmBlacksmithFlatPattern *fp);

bool cadaclysm_blacksmith_flat_pattern_bend(const struct CadaclysmBlacksmithFlatPattern *fp,
                                            uint32_t i,
                                            struct CadaclysmBlacksmithFlatBend *out);

uint32_t cadaclysm_blacksmith_flat_pattern_fold_bend_count(const struct CadaclysmBlacksmithFlatPattern *fp);

bool cadaclysm_blacksmith_flat_pattern_fold_bend(const struct CadaclysmBlacksmithFlatPattern *fp,
                                                 uint32_t i,
                                                 struct CadaclysmBlacksmithBend *out);

uint32_t cadaclysm_blacksmith_flat_pattern_form_count(const struct CadaclysmBlacksmithFlatPattern *fp);

bool cadaclysm_blacksmith_flat_pattern_form(const struct CadaclysmBlacksmithFlatPattern *fp,
                                            uint32_t i,
                                            struct CadaclysmBlacksmithFlatForm *out);

uint32_t cadaclysm_blacksmith_flat_pattern_form_point_count(const struct CadaclysmBlacksmithFlatPattern *fp,
                                                            uint32_t i);

bool cadaclysm_blacksmith_flat_pattern_form_outline(const struct CadaclysmBlacksmithFlatPattern *fp,
                                                    uint32_t i,
                                                    double *out);

struct CadaclysmBlacksmithFlatPattern *cadaclysm_blacksmith_flat_pattern_trim(const struct CadaclysmBlacksmithFlatPattern *fp,
                                                                              uint32_t relief,
                                                                              double relief_size,
                                                                              uint32_t corner_break,
                                                                              double break_size,
                                                                              double tolerance);

char *cadaclysm_blacksmith_flat_pattern_dxf(const struct CadaclysmBlacksmithFlatPattern *fp,
                                            uint32_t units,
                                            uint32_t flags);

void cadaclysm_blacksmith_flat_pattern_free(struct CadaclysmBlacksmithFlatPattern *fp);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fold_flat(const struct CadaclysmBlacksmithProfile *profile,
                                                                const double *frame,
                                                                const struct CadaclysmBlacksmithBend *bends,
                                                                size_t count,
                                                                const struct CadaclysmBlacksmithSheetRule *rule,
                                                                double tolerance);

int32_t cadaclysm_blacksmith_page_add_flat_pattern(struct CadaclysmBlacksmithPage *page,
                                                   const struct CadaclysmBlacksmithFlatPattern *fp,
                                                   double x,
                                                   double y,
                                                   uint32_t flags);

struct CadaclysmBlacksmithUnrolled *cadaclysm_blacksmith_unroll(const struct CadaclysmBlacksmithSolid *solid,
                                                                const uint32_t *faces,
                                                                size_t face_count,
                                                                const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                size_t curve_count,
                                                                const double *points,
                                                                size_t point_count,
                                                                bool explode,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_unrolled_sheet(const struct CadaclysmBlacksmithUnrolled *u);

uint32_t cadaclysm_blacksmith_unrolled_face_count(const struct CadaclysmBlacksmithUnrolled *u);

bool cadaclysm_blacksmith_unrolled_faces(const struct CadaclysmBlacksmithUnrolled *u,
                                         uint32_t *out);

uint32_t cadaclysm_blacksmith_unrolled_curve_piece_count(const struct CadaclysmBlacksmithUnrolled *u,
                                                         uint32_t curve);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_unrolled_curve_piece(const struct CadaclysmBlacksmithUnrolled *u,
                                                                                uint32_t curve,
                                                                                uint32_t piece);

int32_t cadaclysm_blacksmith_unrolled_point(const struct CadaclysmBlacksmithUnrolled *u,
                                            uint32_t i,
                                            double *out);

uint32_t cadaclysm_blacksmith_unrolled_not_developable_count(const struct CadaclysmBlacksmithUnrolled *u);

bool cadaclysm_blacksmith_unrolled_not_developable(const struct CadaclysmBlacksmithUnrolled *u,
                                                   uint32_t *out);

uint32_t cadaclysm_blacksmith_unrolled_cut_count(const struct CadaclysmBlacksmithUnrolled *u);

bool cadaclysm_blacksmith_unrolled_cuts(const struct CadaclysmBlacksmithUnrolled *u, uint32_t *out);

void cadaclysm_blacksmith_unrolled_free(struct CadaclysmBlacksmithUnrolled *u);

struct CadaclysmBlacksmithSketch *cadaclysm_blacksmith_sketch_new(void);

void cadaclysm_blacksmith_sketch_free(struct CadaclysmBlacksmithSketch *s);

struct CadaclysmBlacksmithSketch *cadaclysm_blacksmith_sketch_from_profile(const struct CadaclysmBlacksmithProfile *profile,
                                                                           bool infer,
                                                                           double tolerance);

uint32_t cadaclysm_blacksmith_sketch_add_point(struct CadaclysmBlacksmithSketch *s,
                                               double x,
                                               double y);

uint32_t cadaclysm_blacksmith_sketch_add_line(struct CadaclysmBlacksmithSketch *s,
                                              uint32_t a,
                                              uint32_t b);

uint32_t cadaclysm_blacksmith_sketch_add_circle(struct CadaclysmBlacksmithSketch *s,
                                                uint32_t centre,
                                                double r);

uint32_t cadaclysm_blacksmith_sketch_add_arc(struct CadaclysmBlacksmithSketch *s,
                                             uint32_t centre,
                                             uint32_t start,
                                             uint32_t end);

uint32_t cadaclysm_blacksmith_sketch_add_bezier(struct CadaclysmBlacksmithSketch *s,
                                                uint32_t start,
                                                double c1x,
                                                double c1y,
                                                double c2x,
                                                double c2y,
                                                double x,
                                                double y);

uint32_t cadaclysm_blacksmith_sketch_add_conic(struct CadaclysmBlacksmithSketch *s,
                                               uint32_t start,
                                               double cx,
                                               double cy,
                                               double x,
                                               double y,
                                               double weight);

uint32_t cadaclysm_blacksmith_sketch_add_nurbs(struct CadaclysmBlacksmithSketch *s,
                                               uint32_t start,
                                               uint32_t degree,
                                               const double *xy,
                                               size_t count,
                                               const double *weights,
                                               const double *knots,
                                               size_t knot_count);

const uint32_t *cadaclysm_blacksmith_sketch_add_rect_at(struct CadaclysmBlacksmithSketch *s,
                                                        double x0,
                                                        double y0,
                                                        double x1,
                                                        double y1,
                                                        size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_circle_at(struct CadaclysmBlacksmithSketch *s,
                                                          double cx,
                                                          double cy,
                                                          double r,
                                                          size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_arc_at(struct CadaclysmBlacksmithSketch *s,
                                                       double cx,
                                                       double cy,
                                                       double sx,
                                                       double sy,
                                                       double ex,
                                                       double ey,
                                                       size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_polygon_at(struct CadaclysmBlacksmithSketch *s,
                                                           double cx,
                                                           double cy,
                                                           double vx,
                                                           double vy,
                                                           uint32_t sides,
                                                           size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_chamfer(struct CadaclysmBlacksmithSketch *s,
                                                    uint32_t a,
                                                    uint32_t b,
                                                    double da,
                                                    double db,
                                                    size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_chamfer_angle(struct CadaclysmBlacksmithSketch *s,
                                                          uint32_t a,
                                                          uint32_t b,
                                                          double da,
                                                          double angle,
                                                          size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_fillet(struct CadaclysmBlacksmithSketch *s,
                                                   uint32_t a,
                                                   uint32_t b,
                                                   double radius,
                                                   const char *radius_expr,
                                                   size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_pattern_rectangular(struct CadaclysmBlacksmithSketch *s,
                                                                const uint32_t *ids,
                                                                size_t n,
                                                                double d1x,
                                                                double d1y,
                                                                uint32_t n1,
                                                                double d2x,
                                                                double d2y,
                                                                uint32_t n2,
                                                                size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_pattern_circular(struct CadaclysmBlacksmithSketch *s,
                                                             const uint32_t *ids,
                                                             size_t n,
                                                             uint32_t centre,
                                                             uint32_t count,
                                                             double step,
                                                             size_t *out_count);

const uint32_t *cadaclysm_blacksmith_sketch_add_polygon_at_expr(struct CadaclysmBlacksmithSketch *s,
                                                                double cx,
                                                                double cy,
                                                                double vx,
                                                                double vy,
                                                                uint32_t sides,
                                                                const char *sides_expr,
                                                                size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_pattern_rectangular_expr(struct CadaclysmBlacksmithSketch *s,
                                                                     const uint32_t *ids,
                                                                     size_t n,
                                                                     double d1x,
                                                                     double d1y,
                                                                     uint32_t n1,
                                                                     const char *n1_expr,
                                                                     double d2x,
                                                                     double d2y,
                                                                     uint32_t n2,
                                                                     const char *n2_expr,
                                                                     size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_pattern_circular_expr(struct CadaclysmBlacksmithSketch *s,
                                                                  const uint32_t *ids,
                                                                  size_t n,
                                                                  uint32_t centre,
                                                                  uint32_t count,
                                                                  const char *count_expr,
                                                                  double step,
                                                                  const char *step_expr,
                                                                  size_t *out_count);

const uint32_t *cadaclysm_blacksmith_sketch_features(struct CadaclysmBlacksmithSketch *s,
                                                     size_t *count);

uint32_t cadaclysm_blacksmith_sketch_feature_kind(const struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t feature);

const uint32_t *cadaclysm_blacksmith_sketch_feature_ids(struct CadaclysmBlacksmithSketch *s,
                                                        uint32_t feature,
                                                        size_t *count);

uint32_t cadaclysm_blacksmith_sketch_count(const struct CadaclysmBlacksmithSketch *s,
                                           uint32_t feature,
                                           uint32_t which);

char *cadaclysm_blacksmith_sketch_count_expression(const struct CadaclysmBlacksmithSketch *s,
                                                   uint32_t feature,
                                                   uint32_t which);

bool cadaclysm_blacksmith_sketch_set_count(struct CadaclysmBlacksmithSketch *s,
                                           uint32_t feature,
                                           uint32_t which,
                                           uint32_t value,
                                           const char *expression,
                                           double *report);

const uint32_t *cadaclysm_blacksmith_sketch_mirror(struct CadaclysmBlacksmithSketch *s,
                                                   const uint32_t *ids,
                                                   size_t n,
                                                   uint32_t line,
                                                   size_t *out_count);

const uint32_t *cadaclysm_blacksmith_sketch_auto_constrain(struct CadaclysmBlacksmithSketch *s,
                                                           double tolerance,
                                                           bool dimensions,
                                                           size_t *count);

uint32_t cadaclysm_blacksmith_sketch_kind(const struct CadaclysmBlacksmithSketch *s,
                                          uint32_t id);

const uint32_t *cadaclysm_blacksmith_sketch_entities(struct CadaclysmBlacksmithSketch *s,
                                                     size_t *count);

bool cadaclysm_blacksmith_sketch_point(const struct CadaclysmBlacksmithSketch *s,
                                       uint32_t id,
                                       double *out);

bool cadaclysm_blacksmith_sketch_set_point(struct CadaclysmBlacksmithSketch *s,
                                           uint32_t id,
                                           double x,
                                           double y);

double cadaclysm_blacksmith_sketch_radius(const struct CadaclysmBlacksmithSketch *s, uint32_t id);

bool cadaclysm_blacksmith_sketch_set_radius(struct CadaclysmBlacksmithSketch *s,
                                            uint32_t id,
                                            double r);

uint32_t cadaclysm_blacksmith_sketch_centre(const struct CadaclysmBlacksmithSketch *s, uint32_t id);

const uint32_t *cadaclysm_blacksmith_sketch_ends(struct CadaclysmBlacksmithSketch *s,
                                                 uint32_t id,
                                                 size_t *count);

bool cadaclysm_blacksmith_sketch_set_construction(struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t id,
                                                  bool on);

bool cadaclysm_blacksmith_sketch_is_construction(const struct CadaclysmBlacksmithSketch *s,
                                                 uint32_t id);

bool cadaclysm_blacksmith_sketch_is_reference(const struct CadaclysmBlacksmithSketch *s,
                                              uint32_t id);

const uint32_t *cadaclysm_blacksmith_sketch_remove_entity(struct CadaclysmBlacksmithSketch *s,
                                                          uint32_t id,
                                                          size_t *count);

uint32_t cadaclysm_blacksmith_sketch_reference(struct CadaclysmBlacksmithSketch *s,
                                               const struct CadaclysmBlacksmithSketch *other,
                                               uint32_t entity);

bool cadaclysm_blacksmith_sketch_update_reference(struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t id,
                                                  const struct CadaclysmBlacksmithSketch *other,
                                                  double *report);

uint32_t cadaclysm_blacksmith_sketch_constrain(struct CadaclysmBlacksmithSketch *s,
                                               uint32_t kind,
                                               const uint32_t *refs,
                                               size_t ref_count,
                                               double value,
                                               bool driving,
                                               uint32_t sense,
                                               uint32_t end);

const uint32_t *cadaclysm_blacksmith_sketch_constraints(struct CadaclysmBlacksmithSketch *s,
                                                        size_t *count);

uint32_t cadaclysm_blacksmith_sketch_constraint_kind(const struct CadaclysmBlacksmithSketch *s,
                                                     uint32_t id);

const uint32_t *cadaclysm_blacksmith_sketch_constraint_refs(struct CadaclysmBlacksmithSketch *s,
                                                            uint32_t id,
                                                            size_t *count);

double cadaclysm_blacksmith_sketch_constraint_value(const struct CadaclysmBlacksmithSketch *s,
                                                    uint32_t id);

bool cadaclysm_blacksmith_sketch_constraint_driving(const struct CadaclysmBlacksmithSketch *s,
                                                    uint32_t id);

uint32_t cadaclysm_blacksmith_sketch_constraint_sense(const struct CadaclysmBlacksmithSketch *s,
                                                      uint32_t id);

uint32_t cadaclysm_blacksmith_sketch_constraint_end(const struct CadaclysmBlacksmithSketch *s,
                                                    uint32_t id);

bool cadaclysm_blacksmith_sketch_is_joint_tangent(const struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t id);

bool cadaclysm_blacksmith_sketch_remove(struct CadaclysmBlacksmithSketch *s, uint32_t id);

bool cadaclysm_blacksmith_sketch_set_value(struct CadaclysmBlacksmithSketch *s,
                                           uint32_t id,
                                           double value,
                                           double *report);

bool cadaclysm_blacksmith_sketch_set_driving(struct CadaclysmBlacksmithSketch *s,
                                             uint32_t id,
                                             bool driving,
                                             double *report);

double cadaclysm_blacksmith_sketch_measure(const struct CadaclysmBlacksmithSketch *s, uint32_t id);

bool cadaclysm_blacksmith_sketch_set_dimension_name(struct CadaclysmBlacksmithSketch *s,
                                                    uint32_t id,
                                                    const char *name);

char *cadaclysm_blacksmith_sketch_dimension_name(const struct CadaclysmBlacksmithSketch *s,
                                                 uint32_t id);

bool cadaclysm_blacksmith_sketch_set_expression(struct CadaclysmBlacksmithSketch *s,
                                                uint32_t id,
                                                const char *text,
                                                double *report);

char *cadaclysm_blacksmith_sketch_expression(const struct CadaclysmBlacksmithSketch *s,
                                             uint32_t id);

bool cadaclysm_blacksmith_sketch_param_set(struct CadaclysmBlacksmithSketch *s,
                                           const char *name,
                                           double value,
                                           const char *expression,
                                           double *report);

bool cadaclysm_blacksmith_sketch_param_remove(struct CadaclysmBlacksmithSketch *s,
                                              const char *name);

char *cadaclysm_blacksmith_sketch_params(const struct CadaclysmBlacksmithSketch *s);

bool cadaclysm_blacksmith_sketch_rename(struct CadaclysmBlacksmithSketch *s,
                                        const char *from,
                                        const char *to);

char *cadaclysm_blacksmith_sketch_to_json(const struct CadaclysmBlacksmithSketch *s);

struct CadaclysmBlacksmithSketch *cadaclysm_blacksmith_sketch_from_json(const char *text);

bool cadaclysm_blacksmith_sketch_solve(struct CadaclysmBlacksmithSketch *s, double *report);

bool cadaclysm_blacksmith_sketch_drag(struct CadaclysmBlacksmithSketch *s,
                                      const uint32_t *points,
                                      const double *xy,
                                      size_t count,
                                      double *report);

const uint32_t *cadaclysm_blacksmith_sketch_report_ids(const struct CadaclysmBlacksmithSketch *s,
                                                       size_t *count);

bool cadaclysm_blacksmith_sketch_diagnose(struct CadaclysmBlacksmithSketch *s, double *out);

const uint32_t *cadaclysm_blacksmith_sketch_dof_list(struct CadaclysmBlacksmithSketch *s,
                                                     uint32_t which,
                                                     size_t *count);

bool cadaclysm_blacksmith_sketch_dof_part(const struct CadaclysmBlacksmithSketch *s,
                                          uint32_t part,
                                          double *out);

const uint32_t *cadaclysm_blacksmith_sketch_dof_part_list(struct CadaclysmBlacksmithSketch *s,
                                                          uint32_t part,
                                                          uint32_t which,
                                                          size_t *count);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_sketch_profiles(const struct CadaclysmBlacksmithSketch *s,
                                                                            double tolerance);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_sketch_open_chains(const struct CadaclysmBlacksmithSketch *s,
                                                                               double tolerance);

uint32_t cadaclysm_blacksmith_sketch_add_ellipse(struct CadaclysmBlacksmithSketch *s,
                                                 uint32_t centre,
                                                 uint32_t major,
                                                 uint32_t minor);

uint32_t cadaclysm_blacksmith_sketch_add_elliptical_arc(struct CadaclysmBlacksmithSketch *s,
                                                        uint32_t centre,
                                                        uint32_t major,
                                                        uint32_t minor,
                                                        uint32_t start,
                                                        uint32_t end);

uint32_t cadaclysm_blacksmith_sketch_add_fitted_spline(struct CadaclysmBlacksmithSketch *s,
                                                       const uint32_t *points,
                                                       size_t n,
                                                       uint32_t start_handle,
                                                       uint32_t end_handle);

uint32_t cadaclysm_blacksmith_sketch_add_text(struct CadaclysmBlacksmithSketch *s,
                                              uint32_t anchor,
                                              uint32_t top,
                                              const char *text,
                                              const char *font);

const uint32_t *cadaclysm_blacksmith_sketch_add_ellipse_at(struct CadaclysmBlacksmithSketch *s,
                                                           double cx,
                                                           double cy,
                                                           double mx,
                                                           double my,
                                                           double minor,
                                                           size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_elliptical_arc_at(struct CadaclysmBlacksmithSketch *s,
                                                                  double cx,
                                                                  double cy,
                                                                  double mx,
                                                                  double my,
                                                                  double minor,
                                                                  double sx,
                                                                  double sy,
                                                                  double ex,
                                                                  double ey,
                                                                  size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_fitted_spline_at(struct CadaclysmBlacksmithSketch *s,
                                                                 const double *xy,
                                                                 size_t n,
                                                                 double shx,
                                                                 double shy,
                                                                 double ehx,
                                                                 double ehy,
                                                                 size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_text_at(struct CadaclysmBlacksmithSketch *s,
                                                        double x,
                                                        double y,
                                                        double size,
                                                        double angle,
                                                        const char *text,
                                                        const char *font,
                                                        size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_equation_curve_at(struct CadaclysmBlacksmithSketch *s,
                                                                  const char *x,
                                                                  const char *y,
                                                                  const char *var,
                                                                  double t0,
                                                                  double t1,
                                                                  const char *params_json,
                                                                  double tolerance,
                                                                  size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_spline_handles(struct CadaclysmBlacksmithSketch *s,
                                                           uint32_t id,
                                                           size_t *count);

char *cadaclysm_blacksmith_sketch_text(const struct CadaclysmBlacksmithSketch *s, uint32_t id);

char *cadaclysm_blacksmith_sketch_text_font(const struct CadaclysmBlacksmithSketch *s, uint32_t id);

bool cadaclysm_blacksmith_sketch_set_text(struct CadaclysmBlacksmithSketch *s,
                                          uint32_t id,
                                          const char *text);

const uint32_t *cadaclysm_blacksmith_sketch_add_slot_at(struct CadaclysmBlacksmithSketch *s,
                                                        double ax,
                                                        double ay,
                                                        double bx,
                                                        double by,
                                                        double width,
                                                        size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_slot_centre_at(struct CadaclysmBlacksmithSketch *s,
                                                               double cx,
                                                               double cy,
                                                               double ex,
                                                               double ey,
                                                               double width,
                                                               size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_slot_overall_at(struct CadaclysmBlacksmithSketch *s,
                                                                double ax,
                                                                double ay,
                                                                double bx,
                                                                double by,
                                                                double width,
                                                                size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_arc_slot_at(struct CadaclysmBlacksmithSketch *s,
                                                            double cx,
                                                            double cy,
                                                            double sx,
                                                            double sy,
                                                            double ex,
                                                            double ey,
                                                            double width,
                                                            size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_arc_slot_through_at(struct CadaclysmBlacksmithSketch *s,
                                                                    double sx,
                                                                    double sy,
                                                                    double mx,
                                                                    double my,
                                                                    double ex,
                                                                    double ey,
                                                                    double width,
                                                                    size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_circle_two_tangents(struct CadaclysmBlacksmithSketch *s,
                                                                    uint32_t a,
                                                                    uint32_t b,
                                                                    double r,
                                                                    double hx,
                                                                    double hy,
                                                                    size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_add_circle_three_tangents(struct CadaclysmBlacksmithSketch *s,
                                                                      uint32_t a,
                                                                      uint32_t b,
                                                                      uint32_t c,
                                                                      double hx,
                                                                      double hy,
                                                                      size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_split(struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t curve,
                                                  double x,
                                                  double y,
                                                  size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_break(struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t curve,
                                                  double x,
                                                  double y,
                                                  size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_trim(struct CadaclysmBlacksmithSketch *s,
                                                 uint32_t curve,
                                                 double x,
                                                 double y,
                                                 size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_extend(struct CadaclysmBlacksmithSketch *s,
                                                   uint32_t curve,
                                                   uint32_t end,
                                                   size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_offset(struct CadaclysmBlacksmithSketch *s,
                                                   const uint32_t *curves,
                                                   size_t n,
                                                   double distance,
                                                   bool two_sided,
                                                   size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_project_edges(struct CadaclysmBlacksmithSketch *s,
                                                          const struct CadaclysmBlacksmithSolid *solid,
                                                          const uint32_t *edges,
                                                          size_t n,
                                                          const double *frame,
                                                          bool construction,
                                                          size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_project_faces(struct CadaclysmBlacksmithSketch *s,
                                                          const struct CadaclysmBlacksmithSolid *solid,
                                                          const uint32_t *faces,
                                                          size_t n,
                                                          const double *frame,
                                                          bool construction,
                                                          size_t *count);

uint32_t cadaclysm_blacksmith_sketch_reference_face(struct CadaclysmBlacksmithSketch *s,
                                                    const struct CadaclysmBlacksmithSolid *solid,
                                                    uint32_t face,
                                                    const double *frame);

const uint32_t *cadaclysm_blacksmith_sketch_project_silhouette(struct CadaclysmBlacksmithSketch *s,
                                                               const struct CadaclysmBlacksmithSolid *solid,
                                                               const uint32_t *faces,
                                                               size_t n,
                                                               const double *frame,
                                                               bool construction,
                                                               double tolerance,
                                                               size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_pierce_edges(struct CadaclysmBlacksmithSketch *s,
                                                         const struct CadaclysmBlacksmithSolid *solid,
                                                         const uint32_t *edges,
                                                         size_t n,
                                                         const double *frame,
                                                         size_t *count);

uint32_t cadaclysm_blacksmith_sketch_add_parabola(struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t vertex,
                                                  uint32_t focus,
                                                  uint32_t start,
                                                  uint32_t end);

uint32_t cadaclysm_blacksmith_sketch_add_text_box(struct CadaclysmBlacksmithSketch *s,
                                                  uint32_t corner,
                                                  uint32_t opposite,
                                                  const char *text,
                                                  const char *font,
                                                  double height,
                                                  uint32_t halign,
                                                  uint32_t valign);

uint32_t cadaclysm_blacksmith_sketch_add_text_path(struct CadaclysmBlacksmithSketch *s,
                                                   uint32_t curve,
                                                   const char *text,
                                                   const char *font,
                                                   double height,
                                                   bool fit);

uint32_t cadaclysm_blacksmith_sketch_add_image(struct CadaclysmBlacksmithSketch *s,
                                               uint32_t origin,
                                               uint32_t along,
                                               const uint8_t *rgba,
                                               uint32_t width,
                                               uint32_t height);

bool cadaclysm_blacksmith_sketch_image_size(const struct CadaclysmBlacksmithSketch *s,
                                            uint32_t id,
                                            uint32_t *out);

uint8_t *cadaclysm_blacksmith_sketch_image_rgba(const struct CadaclysmBlacksmithSketch *s,
                                                uint32_t id,
                                                size_t *len);

bool cadaclysm_blacksmith_sketch_image_corners(const struct CadaclysmBlacksmithSketch *s,
                                               uint32_t id,
                                               const double *frame,
                                               double *out);

uint32_t cadaclysm_blacksmith_sketch_define_block(struct CadaclysmBlacksmithSketch *s,
                                                  const char *name,
                                                  const uint32_t *entities,
                                                  size_t n,
                                                  uint32_t base);

const uint32_t *cadaclysm_blacksmith_sketch_insert_block(struct CadaclysmBlacksmithSketch *s,
                                                         uint32_t block,
                                                         double x,
                                                         double y,
                                                         double angle,
                                                         size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_blocks(struct CadaclysmBlacksmithSketch *s,
                                                   size_t *count);

char *cadaclysm_blacksmith_sketch_block_name(const struct CadaclysmBlacksmithSketch *s,
                                             uint32_t block);

const uint32_t *cadaclysm_blacksmith_sketch_block_definition(struct CadaclysmBlacksmithSketch *s,
                                                             uint32_t block,
                                                             size_t *count);

uint32_t cadaclysm_blacksmith_sketch_block_instance_count(const struct CadaclysmBlacksmithSketch *s,
                                                          uint32_t block);

const uint32_t *cadaclysm_blacksmith_sketch_block_instance(struct CadaclysmBlacksmithSketch *s,
                                                           uint32_t block,
                                                           uint32_t index,
                                                           size_t *count);

const uint32_t *cadaclysm_blacksmith_sketch_intersect_plane(struct CadaclysmBlacksmithSketch *s,
                                                            const struct CadaclysmBlacksmithSolid *solid,
                                                            const double *frame,
                                                            bool construction,
                                                            double tolerance,
                                                            size_t *count);

struct CadaclysmBlacksmithSquished *cadaclysm_blacksmith_squish(const struct CadaclysmBlacksmithSolid *solid,
                                                                const uint32_t *faces,
                                                                size_t face_count,
                                                                const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                size_t curve_count,
                                                                const double *points,
                                                                size_t point_count,
                                                                bool explode,
                                                                uint32_t deformation,
                                                                bool preserve_boundary,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_squished_sheet(const struct CadaclysmBlacksmithSquished *q);

uint32_t cadaclysm_blacksmith_squished_face_count(const struct CadaclysmBlacksmithSquished *q);

bool cadaclysm_blacksmith_squished_faces(const struct CadaclysmBlacksmithSquished *q,
                                         uint32_t *out);

bool cadaclysm_blacksmith_squished_distortion(const struct CadaclysmBlacksmithSquished *q,
                                              double *out);

uint32_t cadaclysm_blacksmith_squished_exact_count(const struct CadaclysmBlacksmithSquished *q);

bool cadaclysm_blacksmith_squished_exact(const struct CadaclysmBlacksmithSquished *q,
                                         uint32_t *out);

uint32_t cadaclysm_blacksmith_squished_curve_piece_count(const struct CadaclysmBlacksmithSquished *q,
                                                         uint32_t curve);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_squished_curve_piece(const struct CadaclysmBlacksmithSquished *q,
                                                                                uint32_t curve,
                                                                                uint32_t piece);

int32_t cadaclysm_blacksmith_squished_point(const struct CadaclysmBlacksmithSquished *q,
                                            uint32_t i,
                                            double *out);

void cadaclysm_blacksmith_squished_free(struct CadaclysmBlacksmithSquished *q);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_cuboid(double x, double y, double z);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_cylinder(double r, double h);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_cone(double r, double h);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sphere(double r);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_ellipsoid(double rx, double ry, double rz);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_torus(double major, double minor);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_wedge(double x,
                                                            double y,
                                                            double z,
                                                            double top_x);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_pyramid(uint32_t sides, double r, double h);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude(const struct CadaclysmBlacksmithProfile *profile,
                                                              const double *frame,
                                                              double height);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_open(const struct CadaclysmBlacksmithProfile *profile,
                                                                   const double *frame,
                                                                   double height);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_between(const struct CadaclysmBlacksmithProfile *profile,
                                                                      const double *frame,
                                                                      const double *bottom,
                                                                      const double *top);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_open_between(const struct CadaclysmBlacksmithProfile *profile,
                                                                           const double *frame,
                                                                           const double *bottom,
                                                                           const double *top);

bool cadaclysm_blacksmith_frame_midplane(const double *a, const double *b, double *out);

bool cadaclysm_blacksmith_frame_through(const double *p,
                                        const double *q,
                                        const double *r,
                                        double *out);

bool cadaclysm_blacksmith_slant_of_plane(const double *frame,
                                         const double *point,
                                         const double *normal,
                                         double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_tapered(const struct CadaclysmBlacksmithProfile *profile,
                                                                      const double *frame,
                                                                      double height,
                                                                      double taper);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_open_tapered(const struct CadaclysmBlacksmithProfile *profile,
                                                                           const double *frame,
                                                                           double height,
                                                                           double taper);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_loft(const struct CadaclysmBlacksmithProfile *a,
                                                           const double *frame_a,
                                                           const struct CadaclysmBlacksmithProfile *b,
                                                           const double *frame_b);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_loft_open(const struct CadaclysmBlacksmithProfile *a,
                                                                const double *frame_a,
                                                                const struct CadaclysmBlacksmithProfile *b,
                                                                const double *frame_b);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_loft_through(const struct CadaclysmBlacksmithProfile *const *profiles,
                                                                   const double *frames,
                                                                   size_t count);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_loft_through_open(const struct CadaclysmBlacksmithProfile *const *profiles,
                                                                        const double *frames,
                                                                        size_t count);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_revolve(const struct CadaclysmBlacksmithProfile *profile,
                                                              const double *axis,
                                                              double angle);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_coil(const struct CadaclysmBlacksmithProfile *profile,
                                                           const double *axis,
                                                           double pitch,
                                                           double turns);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_coil_shaped(const struct CadaclysmBlacksmithProfile *profile,
                                                                  const double *axis,
                                                                  double pitch,
                                                                  double turns,
                                                                  double taper,
                                                                  double spiral);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_revolve_open(const struct CadaclysmBlacksmithProfile *profile,
                                                                   const double *axis,
                                                                   double angle);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_revolve_in_plane(const struct CadaclysmBlacksmithProfile *profile,
                                                                       const double *frame,
                                                                       const double *axis,
                                                                       double angle);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_revolve_open_in_plane(const struct CadaclysmBlacksmithProfile *profile,
                                                                            const double *frame,
                                                                            const double *axis,
                                                                            double angle);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_extrude_faces(const struct CadaclysmBlacksmithSolid *sheet,
                                                                    double height);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_face(const struct CadaclysmBlacksmithProfile *profile,
                                                           const double *frame);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_face_sheet(const struct CadaclysmBlacksmithSolid *solid,
                                                                 uint32_t face);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_offset(const struct CadaclysmBlacksmithSolid *solid,
                                                                   double distance,
                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_offset_face(const struct CadaclysmBlacksmithSolid *solid,
                                                                        uint32_t face,
                                                                        double distance,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_split_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                        const uint32_t *faces,
                                                                        const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                        size_t count,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_split_along_silhouette(const struct CadaclysmBlacksmithSolid *solid,
                                                                                   double x,
                                                                                   double y,
                                                                                   double z,
                                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_untrim(const struct CadaclysmBlacksmithSolid *solid,
                                                                   uint32_t face,
                                                                   uint32_t which,
                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_divide_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                         uint32_t how,
                                                                         double figure,
                                                                         double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_heal_small_solids(const struct CadaclysmBlacksmithSolid *solid,
                                                                              double volume,
                                                                              double width,
                                                                              uint32_t mode,
                                                                              double tolerance,
                                                                              uint32_t *counts);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_reshape(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const uint32_t *remove_faces,
                                                                    size_t remove_face_count,
                                                                    const uint32_t *replace_faces,
                                                                    const struct CadaclysmBlacksmithSolid *const *sheets,
                                                                    size_t replace_face_count,
                                                                    const uint32_t *remove_edges,
                                                                    size_t remove_edge_count,
                                                                    const uint32_t *replace_edges,
                                                                    const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                    size_t replace_edge_count,
                                                                    const uint32_t *remove_vertices,
                                                                    size_t remove_vertex_count,
                                                                    const uint32_t *replace_vertices,
                                                                    const double *points,
                                                                    size_t replace_vertex_count,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_unstitch(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const uint32_t *faces,
                                                                     size_t count,
                                                                     bool together);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_ruled_from_edges(const struct CadaclysmBlacksmithSolid *solid,
                                                                             const uint32_t *edges,
                                                                             size_t count,
                                                                             uint32_t kind,
                                                                             double x,
                                                                             double y,
                                                                             double z,
                                                                             double distance,
                                                                             double angle,
                                                                             bool alternate,
                                                                             double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_change_seam(const struct CadaclysmBlacksmithSolid *solid,
                                                                        uint32_t face,
                                                                        bool along_u,
                                                                        double parameter,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_merge_surfaces(const struct CadaclysmBlacksmithSolid *a,
                                                                           const struct CadaclysmBlacksmithSolid *b,
                                                                           double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_replace_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                          const uint32_t *faces,
                                                                          size_t count,
                                                                          const struct CadaclysmBlacksmithSolid *target,
                                                                          uint32_t target_face,
                                                                          double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_extend_faces_to_connect(const struct CadaclysmBlacksmithSolid *solid,
                                                                                    uint32_t face_a,
                                                                                    uint32_t face_b,
                                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_drop_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                 const uint32_t *faces,
                                                                 size_t count);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_place(const struct CadaclysmBlacksmithSolid *solid,
                                                            const double *frame);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_translate_profile(const struct CadaclysmBlacksmithProfile *profile,
                                                                          double dx,
                                                                          double dy);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_rotate(const struct CadaclysmBlacksmithProfile *profile,
                                                                       double cx,
                                                                       double cy,
                                                                       double radians);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_scale(const struct CadaclysmBlacksmithProfile *profile,
                                                                      double cx,
                                                                      double cy,
                                                                      double sx,
                                                                      double sy);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_mirror(const struct CadaclysmBlacksmithProfile *profile,
                                                                       double px,
                                                                       double py,
                                                                       double dx,
                                                                       double dy);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_transform2d(const struct CadaclysmBlacksmithProfile *profile,
                                                                            const double *m);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_insert_vertex(const struct CadaclysmBlacksmithProfile *profile,
                                                                              double s);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_remove_vertex(const struct CadaclysmBlacksmithProfile *profile,
                                                                              uint32_t i);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_smooth_vertex(const struct CadaclysmBlacksmithProfile *profile,
                                                                              uint32_t i,
                                                                              bool smooth);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_translate(const struct CadaclysmBlacksmithSolid *solid,
                                                                double dx,
                                                                double dy,
                                                                double dz);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_scaled(const struct CadaclysmBlacksmithSolid *solid,
                                                             double factor);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_transform(const struct CadaclysmBlacksmithSolid *solid,
                                                                      const double *matrix,
                                                                      uint32_t *inexact_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_convert_to_nurbs(const struct CadaclysmBlacksmithSolid *solid,
                                                                             uint32_t level,
                                                                             uint32_t *inexact_out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rotate(const struct CadaclysmBlacksmithSolid *solid,
                                                             const double *axis,
                                                             double radians);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_mirror(const struct CadaclysmBlacksmithSolid *solid,
                                                             const double *plane);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_coloured(const struct CadaclysmBlacksmithSolid *solid,
                                                               uint32_t face,
                                                               double r,
                                                               double g,
                                                               double b);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_edges_coloured(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const uint32_t *edges,
                                                                     size_t count,
                                                                     double r,
                                                                     double g,
                                                                     double b);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_join(const struct CadaclysmBlacksmithSolid *a,
                                                           const struct CadaclysmBlacksmithSolid *b,
                                                           double tolerance,
                                                           CadaclysmBlacksmithProgress progress,
                                                           void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_cut(const struct CadaclysmBlacksmithSolid *a,
                                                          const struct CadaclysmBlacksmithSolid *b,
                                                          double tolerance,
                                                          CadaclysmBlacksmithProgress progress,
                                                          void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_common(const struct CadaclysmBlacksmithSolid *a,
                                                             const struct CadaclysmBlacksmithSolid *b,
                                                             double tolerance,
                                                             CadaclysmBlacksmithProgress progress,
                                                             void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_sheet(const struct CadaclysmBlacksmithSolid *sheet,
                                                                  const struct CadaclysmBlacksmithSolid *tool,
                                                                  double tolerance,
                                                                  CadaclysmBlacksmithProgress progress,
                                                                  void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_trim(const struct CadaclysmBlacksmithSolid *sheet,
                                                           const struct CadaclysmBlacksmithSolid *tool,
                                                           bool keep_inside,
                                                           double tolerance,
                                                           CadaclysmBlacksmithProgress progress,
                                                           void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet(const struct CadaclysmBlacksmithSolid *solid,
                                                             const uint32_t *edges,
                                                             size_t count,
                                                             double radius,
                                                             double tolerance,
                                                             CadaclysmBlacksmithProgress progress,
                                                             void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_varying(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const uint32_t *edges,
                                                                     size_t count,
                                                                     double radius_start,
                                                                     double radius_end,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_each(const struct CadaclysmBlacksmithSolid *solid,
                                                                  const uint32_t *edges,
                                                                  const double *radii,
                                                                  size_t count,
                                                                  double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_law(const struct CadaclysmBlacksmithSolid *solid,
                                                                 const uint32_t *edges,
                                                                 size_t count,
                                                                 const double *shares,
                                                                 const double *radii,
                                                                 size_t station_count,
                                                                 double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_law_expr(const struct CadaclysmBlacksmithSolid *solid,
                                                                      const uint32_t *edges,
                                                                      size_t count,
                                                                      const char *expression,
                                                                      double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_shaped(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const uint32_t *edges,
                                                                    size_t count,
                                                                    double radius,
                                                                    uint32_t shape,
                                                                    double rho,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_setback(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const uint32_t *edges,
                                                                     size_t count,
                                                                     double radius,
                                                                     double setback,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_partial(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const uint32_t *edges,
                                                                     size_t count,
                                                                     double radius,
                                                                     double start_offset,
                                                                     double end_offset,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_run_out(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const uint32_t *edges,
                                                                     size_t count,
                                                                     double radius,
                                                                     double start_offset,
                                                                     double end_offset,
                                                                     double run_out,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_chord(const struct CadaclysmBlacksmithSolid *solid,
                                                                   const uint32_t *edges,
                                                                   size_t count,
                                                                   double chord,
                                                                   double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_asymmetric(const struct CadaclysmBlacksmithSolid *solid,
                                                                        const uint32_t *edges,
                                                                        size_t count,
                                                                        uint32_t face,
                                                                        double distance,
                                                                        double distance_other,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_elliptical(const struct CadaclysmBlacksmithSolid *solid,
                                                                        const uint32_t *edges,
                                                                        size_t count,
                                                                        uint32_t face,
                                                                        double distance,
                                                                        double distance_other,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_full_round(const struct CadaclysmBlacksmithSolid *solid,
                                                                        uint32_t side,
                                                                        uint32_t centre,
                                                                        uint32_t other_side,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_fillet_rule(const struct CadaclysmBlacksmithSolid *solid,
                                                                  const uint32_t *faces,
                                                                  size_t face_count,
                                                                  const uint32_t *between,
                                                                  size_t between_count,
                                                                  uint32_t rule,
                                                                  double radius,
                                                                  double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer(const struct CadaclysmBlacksmithSolid *solid,
                                                              const uint32_t *edges,
                                                              size_t count,
                                                              double distance,
                                                              double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_refillet(const struct CadaclysmBlacksmithSolid *solid,
                                                               uint32_t face,
                                                               double radius,
                                                               double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_reorder_blends(const struct CadaclysmBlacksmithSolid *solid,
                                                                     uint32_t first,
                                                                     uint32_t second,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_unfillet(const struct CadaclysmBlacksmithSolid *solid,
                                                               uint32_t face);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rechamfer(const struct CadaclysmBlacksmithSolid *solid,
                                                                uint32_t face,
                                                                double distance,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_unchamfer(const struct CadaclysmBlacksmithSolid *solid,
                                                                uint32_t face);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_push_pull(const struct CadaclysmBlacksmithSolid *solid,
                                                                uint32_t face,
                                                                double distance,
                                                                double tolerance,
                                                                CadaclysmBlacksmithProgress progress,
                                                                void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_push_pull_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                      const uint32_t *faces,
                                                                      size_t count,
                                                                      double distance,
                                                                      double tolerance,
                                                                      CadaclysmBlacksmithProgress progress,
                                                                      void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split(const struct CadaclysmBlacksmithSolid *solid,
                                                            const struct CadaclysmBlacksmithSolid *tool,
                                                            double tolerance,
                                                            CadaclysmBlacksmithProgress progress,
                                                            void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_by_plane(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const double *plane,
                                                                     double tolerance,
                                                                     CadaclysmBlacksmithProgress progress,
                                                                     void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_split_by_profile(const struct CadaclysmBlacksmithSolid *solid,
                                                                       const struct CadaclysmBlacksmithProfile *profile,
                                                                       const double *frame,
                                                                       double tolerance,
                                                                       CadaclysmBlacksmithProgress progress,
                                                                       void *user);

uint32_t cadaclysm_blacksmith_lump_count(const struct CadaclysmBlacksmithSolid *solid);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_lump(const struct CadaclysmBlacksmithSolid *solid,
                                                           uint32_t index);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_merge_flush(const struct CadaclysmBlacksmithSolid *solid);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_shell(const struct CadaclysmBlacksmithSolid *solid,
                                                            double thickness,
                                                            const uint32_t *open_faces,
                                                            size_t count,
                                                            double tolerance,
                                                            CadaclysmBlacksmithProgress progress,
                                                            void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_shell_varied(const struct CadaclysmBlacksmithSolid *solid,
                                                                   double thickness,
                                                                   const uint32_t *open_faces,
                                                                   size_t open_count,
                                                                   const uint32_t *faces,
                                                                   const double *thicknesses,
                                                                   size_t count,
                                                                   double tolerance,
                                                                   CadaclysmBlacksmithProgress progress,
                                                                   void *user);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_thicken(const struct CadaclysmBlacksmithSolid *solid,
                                                              double thickness,
                                                              double tolerance,
                                                              CadaclysmBlacksmithProgress progress,
                                                              void *user);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_nurbs_surface_rail_revolve(const struct CadaclysmBlacksmithNurbsCurve *profile,
                                                                                        const struct CadaclysmBlacksmithNurbsCurve *rail,
                                                                                        const double *axis,
                                                                                        bool scale_height);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rail_revolve(const struct CadaclysmBlacksmithNurbsCurve *profile,
                                                                   const struct CadaclysmBlacksmithNurbsCurve *rail,
                                                                   const double *axis,
                                                                   bool scale_height,
                                                                   bool solid);

struct CadaclysmBlacksmithProfileList *cadaclysm_blacksmith_spun_profile(const struct CadaclysmBlacksmithSolid *const *solids,
                                                                         size_t count,
                                                                         const double *axis,
                                                                         const double *toward,
                                                                         double tolerance,
                                                                         double *deviation_out,
                                                                         uint32_t *fitted_out);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_cuboid(double sx,
                                                                 double sy,
                                                                 double sz,
                                                                 uint32_t nx,
                                                                 uint32_t ny,
                                                                 uint32_t nz);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_cylinder(double radius,
                                                                   double height,
                                                                   uint32_t sides,
                                                                   uint32_t rings,
                                                                   bool creased_rims);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_sphere(double radius, uint32_t segments);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_torus(double major,
                                                                double minor,
                                                                uint32_t around,
                                                                uint32_t tube);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_from_parts(const double *positions,
                                                                     uint32_t vertex_count,
                                                                     const uint32_t *face_sizes,
                                                                     uint32_t face_count,
                                                                     const uint32_t *face_indices,
                                                                     uint32_t index_count,
                                                                     const uint32_t *creases,
                                                                     uint32_t crease_count,
                                                                     const uint32_t *pins,
                                                                     uint32_t pin_count,
                                                                     int32_t symmetry_axis,
                                                                     double symmetry_tolerance);

bool cadaclysm_blacksmith_subd_parts(const struct CadaclysmBlacksmithSubd *subd,
                                     struct CadaclysmBlacksmithSubdParts *out);

void cadaclysm_blacksmith_subd_free(struct CadaclysmBlacksmithSubd *subd);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_transform(const struct CadaclysmBlacksmithSubd *subd,
                                                                    uint32_t kind,
                                                                    const uint32_t *ids,
                                                                    uint32_t id_count,
                                                                    const double *matrix);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_set_crease(const struct CadaclysmBlacksmithSubd *subd,
                                                                     const uint32_t *edges,
                                                                     uint32_t edge_count,
                                                                     bool on);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_set_pin(const struct CadaclysmBlacksmithSubd *subd,
                                                                  const uint32_t *vertices,
                                                                  uint32_t vertex_count,
                                                                  bool on);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_extrude(const struct CadaclysmBlacksmithSubd *subd,
                                                                  const uint32_t *faces,
                                                                  uint32_t face_count,
                                                                  double distance);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_inset(const struct CadaclysmBlacksmithSubd *subd,
                                                                const uint32_t *faces,
                                                                uint32_t face_count,
                                                                double amount,
                                                                bool individual);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_subdivide(const struct CadaclysmBlacksmithSubd *subd,
                                                                    const uint32_t *faces,
                                                                    uint32_t face_count);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_insert_loop(const struct CadaclysmBlacksmithSubd *subd,
                                                                      uint32_t a,
                                                                      uint32_t b,
                                                                      double at);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_mirror_on(const struct CadaclysmBlacksmithSubd *subd,
                                                                    uint32_t axis);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_mirror_off(const struct CadaclysmBlacksmithSubd *subd);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_full(const struct CadaclysmBlacksmithSubd *subd);

struct CadaclysmBlacksmithSubd *cadaclysm_blacksmith_subd_edge_loop(const struct CadaclysmBlacksmithSubd *subd,
                                                                    uint32_t a,
                                                                    uint32_t b);

bool cadaclysm_blacksmith_subd_smooth_mesh(const struct CadaclysmBlacksmithSubd *subd,
                                           uint32_t levels,
                                           struct CadaclysmBlacksmithSubdMesh *out);

bool cadaclysm_blacksmith_subd_pick(const struct CadaclysmBlacksmithSubd *subd,
                                    const double *point,
                                    uint32_t kind,
                                    uint32_t *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_subd_to_solid(const struct CadaclysmBlacksmithSubd *subd,
                                                                    double tolerance,
                                                                    double g1_angle,
                                                                    uint32_t max_levels,
                                                                    struct CadaclysmBlacksmithSubdReport *report);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_subd_to_solid_with(const struct CadaclysmBlacksmithSubd *subd,
                                                                         double tolerance,
                                                                         double g1_angle,
                                                                         uint32_t max_levels,
                                                                         bool pack,
                                                                         struct CadaclysmBlacksmithSubdReport *report,
                                                                         struct CadaclysmBlacksmithSubdPacking *packing);

struct CadaclysmBlacksmithSweepPath *cadaclysm_blacksmith_sweep_path_begin(double x,
                                                                           double y,
                                                                           double z);

bool cadaclysm_blacksmith_sweep_path_line_to(struct CadaclysmBlacksmithSweepPath *p,
                                             double x,
                                             double y,
                                             double z);

bool cadaclysm_blacksmith_sweep_path_arc(struct CadaclysmBlacksmithSweepPath *p,
                                         double cx,
                                         double cy,
                                         double cz,
                                         double ax,
                                         double ay,
                                         double az,
                                         double angle);

struct CadaclysmBlacksmithSweepPath *cadaclysm_blacksmith_sweep_path_along(const struct CadaclysmBlacksmithProfile *curve,
                                                                           const double *frame,
                                                                           double tolerance,
                                                                           bool open);

void cadaclysm_blacksmith_sweep_path_free(struct CadaclysmBlacksmithSweepPath *p);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sweep(const struct CadaclysmBlacksmithProfile *profile,
                                                            const double *frame,
                                                            const struct CadaclysmBlacksmithSweepPath *path);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_pipe(const struct CadaclysmBlacksmithSweepPath *path,
                                                           double radius,
                                                           double thickness);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_sweep_open(const struct CadaclysmBlacksmithProfile *profile,
                                                                 const double *frame,
                                                                 const struct CadaclysmBlacksmithSweepPath *path);

struct CadaclysmBlacksmithThicknessGauge *cadaclysm_blacksmith_thickness_gauge_new(const struct CadaclysmBlacksmithSolid *const *solids,
                                                                                   uint32_t count,
                                                                                   double tolerance);

void cadaclysm_blacksmith_thickness_gauge_free(struct CadaclysmBlacksmithThicknessGauge *gauge);

uint32_t cadaclysm_blacksmith_thickness_gauge_body_count(const struct CadaclysmBlacksmithThicknessGauge *gauge);

double cadaclysm_blacksmith_thickness_gauge_tolerance(const struct CadaclysmBlacksmithThicknessGauge *gauge);

bool cadaclysm_blacksmith_thickness_gauge_mesh(const struct CadaclysmBlacksmithThicknessGauge *gauge,
                                               uint32_t body,
                                               struct CadaclysmBlacksmithThicknessMesh *out);

struct CadaclysmBlacksmithThicknesses *cadaclysm_blacksmith_thickness_gauge_measure(const struct CadaclysmBlacksmithThicknessGauge *gauge,
                                                                                    double maximum,
                                                                                    double sharp_angle);

struct CadaclysmBlacksmithThicknesses *cadaclysm_blacksmith_thickness_gauge_at(const struct CadaclysmBlacksmithThicknessGauge *gauge,
                                                                               uint32_t body,
                                                                               uint32_t face,
                                                                               const double *point,
                                                                               double maximum,
                                                                               double sharp_angle);

bool cadaclysm_blacksmith_thickness_gauge_face(const struct CadaclysmBlacksmithThicknessGauge *gauge,
                                               uint32_t body,
                                               uint32_t face,
                                               const double *at,
                                               double maximum,
                                               struct CadaclysmBlacksmithFaceThickness *out);

void cadaclysm_blacksmith_thicknesses_free(struct CadaclysmBlacksmithThicknesses *list);

uint32_t cadaclysm_blacksmith_thicknesses_count(const struct CadaclysmBlacksmithThicknesses *list);

bool cadaclysm_blacksmith_thicknesses_at(const struct CadaclysmBlacksmithThicknesses *list,
                                         uint32_t i,
                                         struct CadaclysmBlacksmithThickness *out);

struct CadaclysmBlacksmithMeshThicknesses *cadaclysm_blacksmith_mesh_thickness(const double *positions,
                                                                               const uint32_t *vertex_counts,
                                                                               const uint32_t *indices,
                                                                               const uint32_t *triangle_counts,
                                                                               uint32_t mesh_count,
                                                                               double maximum,
                                                                               double sharp_angle);

void cadaclysm_blacksmith_mesh_thicknesses_free(struct CadaclysmBlacksmithMeshThicknesses *list);

uint32_t cadaclysm_blacksmith_mesh_thicknesses_count(const struct CadaclysmBlacksmithMeshThicknesses *list);

bool cadaclysm_blacksmith_mesh_thicknesses_at(const struct CadaclysmBlacksmithMeshThicknesses *list,
                                              uint32_t i,
                                              struct CadaclysmBlacksmithMeshThickness *out);

bool cadaclysm_blacksmith_transform_translation(const double *v, double *out);

bool cadaclysm_blacksmith_transform_rotation(const double *axis, double radians, double *out);

bool cadaclysm_blacksmith_transform_mirror(const double *plane,
                                           double *out);

bool cadaclysm_blacksmith_transform_scale(const double *centre, double k, double *out);

bool cadaclysm_blacksmith_transform_scale_xyz(const double *frame,
                                              double sx,
                                              double sy,
                                              double sz,
                                              double *out);

bool cadaclysm_blacksmith_transform_shear(const double *plane,
                                          const double *dir,
                                          double factor,
                                          double *out);

bool cadaclysm_blacksmith_transform_plane_to_plane(const double *a,
                                                   const double *b,
                                                   double *out);

bool cadaclysm_blacksmith_transform_change_basis(const double *from,
                                                 const double *to,
                                                 double *out);

bool cadaclysm_blacksmith_transform_planar_projection(const double *plane,
                                                      double *out);

bool cadaclysm_blacksmith_transform_project_along(const double *plane,
                                                  const double *dir,
                                                  double *out);

bool cadaclysm_blacksmith_transform_compose(const double *a, const double *b, double *out);

bool cadaclysm_blacksmith_transform_inverse(const double *m, double *out);

uint32_t cadaclysm_blacksmith_transform_is_rigid(const double *m, double tolerance);

double cadaclysm_blacksmith_transform_is_similarity(const double *m, double tolerance);

bool cadaclysm_blacksmith_transform_decompose_rigid(const double *m, double tolerance, double *out);

bool cadaclysm_blacksmith_transform_decompose_similarity(const double *m,
                                                         double tolerance,
                                                         double *out);

bool cadaclysm_blacksmith_transform_decompose_affine(const double *m, double *out);

bool cadaclysm_blacksmith_quaternion_from_axis_angle(const double *dir,
                                                     double radians,
                                                     double *out);

bool cadaclysm_blacksmith_quaternion_from_transform(const double *m, double *out);

bool cadaclysm_blacksmith_quaternion_to_transform(const double *q,
                                                  const double *centre,
                                                  double *out);

bool cadaclysm_blacksmith_quaternion_slerp(const double *a,
                                           const double *b,
                                           double s,
                                           double *out);

uint32_t cadaclysm_blacksmith_value_size(uint32_t kind);

bool cadaclysm_blacksmith_value_check(uint32_t kind, const double *value, double *out);

bool cadaclysm_blacksmith_value_bounds(uint32_t kind, const double *value, double *out);

bool cadaclysm_blacksmith_value_transform(uint32_t kind,
                                          const double *value,
                                          const double *matrix,
                                          double *out);

bool cadaclysm_blacksmith_curve_value_point_at(uint32_t kind,
                                               const double *value,
                                               double t,
                                               double *out);

bool cadaclysm_blacksmith_curve_value_tangent_at(uint32_t kind,
                                                 const double *value,
                                                 double t,
                                                 double *out);

bool cadaclysm_blacksmith_curve_value_length(uint32_t kind, const double *value, double *out);

bool cadaclysm_blacksmith_curve_value_closest_point(uint32_t kind,
                                                    const double *value,
                                                    const double *point,
                                                    double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_curve_value_to_nurbs(uint32_t kind,
                                                                                const double *value);

bool cadaclysm_blacksmith_circle_through(const double *a,
                                         const double *b,
                                         const double *c,
                                         double *out);

bool cadaclysm_blacksmith_arc_through(const double *a,
                                      const double *b,
                                      const double *c,
                                      double *out);

bool cadaclysm_blacksmith_arc_from_start_tangent_end(const double *a,
                                                     const double *tangent,
                                                     const double *c,
                                                     double *out);

bool cadaclysm_blacksmith_ellipse_from_circle(const double *value, double *out);

bool cadaclysm_blacksmith_surface_value_point_at(uint32_t kind,
                                                 const double *value,
                                                 double u,
                                                 double v,
                                                 double *out);

bool cadaclysm_blacksmith_surface_value_normal_at(uint32_t kind,
                                                  const double *value,
                                                  double u,
                                                  double v,
                                                  double *out);

bool cadaclysm_blacksmith_surface_value_closest_point(uint32_t kind,
                                                      const double *value,
                                                      const double *point,
                                                      double *out);

bool cadaclysm_blacksmith_surface_value_domain(uint32_t kind, const double *value, double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_surface_value_nurbs_sheet(uint32_t kind,
                                                                                const double *value);

uint32_t cadaclysm_blacksmith_solid_value_contains(uint32_t kind,
                                                   const double *value,
                                                   const double *point,
                                                   double tolerance);

bool cadaclysm_blacksmith_solid_value_area(uint32_t kind, const double *value, double *out);

bool cadaclysm_blacksmith_solid_value_volume(uint32_t kind, const double *value, double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_value_to_solid(uint32_t kind,
                                                                           const double *value);

bool cadaclysm_blacksmith_cuboid_from_bounds(const double *min, const double *max, double *out);

bool cadaclysm_blacksmith_cuboid_around(const double *frame,
                                        const double *xyz,
                                        size_t count,
                                        double *out);

bool cadaclysm_blacksmith_cuboid_corners(const double *value, double *out);

bool cadaclysm_blacksmith_cuboid_point_at(const double *value,
                                          double sx,
                                          double sy,
                                          double sz,
                                          double *out);

bool cadaclysm_blacksmith_cuboid_closest_point(const double *value,
                                               const double *point,
                                               double *out);

bool cadaclysm_blacksmith_rectangle_corners(const double *value, double *out);

bool cadaclysm_blacksmith_rectangle_area(const double *value, double *out);

bool cadaclysm_blacksmith_rectangle_closest_point(const double *value,
                                                  const double *point,
                                                  bool include_interior,
                                                  double *out);

uint32_t cadaclysm_blacksmith_rectangle_contains(const double *value,
                                                 const double *point,
                                                 double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_rectangle_to_sheet(const double *value);

bool cadaclysm_blacksmith_triangle_area(const double *value, double *out);

bool cadaclysm_blacksmith_triangle_perimeter(const double *value, double *out);

bool cadaclysm_blacksmith_triangle_centroid(const double *value, double *out);

bool cadaclysm_blacksmith_triangle_circumcircle(const double *value, double *out);

bool cadaclysm_blacksmith_triangle_point_at(const double *value,
                                            double wa,
                                            double wb,
                                            double wc,
                                            double *out);

bool cadaclysm_blacksmith_triangle_barycentric(const double *value,
                                               const double *point,
                                               double *out);

bool cadaclysm_blacksmith_triangle_closest_point(const double *value,
                                                 const double *point,
                                                 double *out);

bool cadaclysm_blacksmith_triangle_edge(const double *value, uint32_t index, double *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_triangle_to_sheet(const double *value);

bool cadaclysm_blacksmith_ray_point_at(const double *value, double t, double *out);

bool cadaclysm_blacksmith_ray_closest_point(const double *value, const double *point, double *out);

bool cadaclysm_blacksmith_frame_fit(const double *xyz,
                                    size_t count,
                                    double *out,
                                    double *deviation_out);

char *cadaclysm_blacksmith_section_names(void);

bool cadaclysm_blacksmith_section_dimensions(const char *designation, uint32_t *kind, double *out);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_section_profile(const char *designation);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_section_custom(uint32_t kind,
                                                                       double h,
                                                                       double b,
                                                                       double t,
                                                                       double tf,
                                                                       double r1,
                                                                       double r2);

struct CadaclysmBlacksmithWeldment *cadaclysm_blacksmith_weldment_new(double tolerance);

void cadaclysm_blacksmith_weldment_free(struct CadaclysmBlacksmithWeldment *w);

int32_t cadaclysm_blacksmith_weldment_add(struct CadaclysmBlacksmithWeldment *w,
                                          const struct CadaclysmBlacksmithProfile *profile,
                                          const double *lines,
                                          size_t count,
                                          uint32_t anchor,
                                          double offset_x,
                                          double offset_y,
                                          double rotation,
                                          bool mirror,
                                          const double *up,
                                          uint32_t corner);

bool cadaclysm_blacksmith_weldment_trim(struct CadaclysmBlacksmithWeldment *w,
                                        uint32_t a,
                                        uint32_t b,
                                        uint32_t kind);

uint32_t cadaclysm_blacksmith_weldment_member_count(const struct CadaclysmBlacksmithWeldment *w);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_weldment_member(const struct CadaclysmBlacksmithWeldment *w,
                                                                      uint32_t i);

bool cadaclysm_blacksmith_weldment_member_info(const struct CadaclysmBlacksmithWeldment *w,
                                               uint32_t i,
                                               struct CadaclysmBlacksmithMemberInfo *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_weldment_end_cap(const struct CadaclysmBlacksmithWeldment *w,
                                                                       uint32_t member,
                                                                       uint32_t end,
                                                                       double thickness,
                                                                       double offset,
                                                                       bool inward);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_weldment_gusset(const struct CadaclysmBlacksmithWeldment *w,
                                                                      uint32_t a,
                                                                      uint32_t b,
                                                                      double leg_a,
                                                                      double leg_b,
                                                                      double thickness,
                                                                      double chamfer,
                                                                      double offset);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_weldment_weld(const struct CadaclysmBlacksmithWeldment *w,
                                                                    uint32_t a,
                                                                    uint32_t b,
                                                                    double size,
                                                                    double *out_length);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_weld_bead(const struct CadaclysmBlacksmithSolid *solid,
                                                                      uint32_t edge,
                                                                      double size,
                                                                      double *out_length);

int32_t cadaclysm_blacksmith_solid_coincidence_transform(const struct CadaclysmBlacksmithSolid *a,
                                                         const struct CadaclysmBlacksmithSolid *b,
                                                         double tolerance,
                                                         double *out);

struct CadaclysmBlacksmithCutList *cadaclysm_blacksmith_cut_list(const struct CadaclysmBlacksmithSolid *const *solids,
                                                                 size_t count,
                                                                 const char *const *tags,
                                                                 double tolerance);

uint32_t cadaclysm_blacksmith_cut_list_group_count(const struct CadaclysmBlacksmithCutList *l);

bool cadaclysm_blacksmith_cut_list_group(const struct CadaclysmBlacksmithCutList *l,
                                         uint32_t g,
                                         struct CadaclysmBlacksmithCutGroup *out);

bool cadaclysm_blacksmith_cut_list_group_bodies(const struct CadaclysmBlacksmithCutList *l,
                                                uint32_t g,
                                                uint32_t *out);

char *cadaclysm_blacksmith_cut_list_group_tag(const struct CadaclysmBlacksmithCutList *l,
                                              uint32_t g);

char *cadaclysm_blacksmith_cut_list_csv(const struct CadaclysmBlacksmithCutList *l);

void cadaclysm_blacksmith_cut_list_free(struct CadaclysmBlacksmithCutList *l);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_mesh_silhouette(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                          bool perspective,
                                                                          const double *v,
                                                                          bool boundary,
                                                                          const double *plane);

uint32_t cadaclysm_blacksmith_nurbs_curve_curve_hits(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                     const struct CadaclysmBlacksmithNurbsCurve *b,
                                                     double tolerance,
                                                     double *out);

bool cadaclysm_blacksmith_nurbs_curve_deviation(const struct CadaclysmBlacksmithNurbsCurve *a,
                                                const struct CadaclysmBlacksmithNurbsCurve *b,
                                                double tolerance,
                                                double *out);

uint32_t cadaclysm_blacksmith_solid_curve_hits(const struct CadaclysmBlacksmithSolid *solid,
                                               const struct CadaclysmBlacksmithNurbsCurve *curve,
                                               int32_t face,
                                               double tolerance,
                                               double *out);

uint32_t cadaclysm_blacksmith_solid_ray_hits(const struct CadaclysmBlacksmithSolid *solid,
                                             const double *origin,
                                             const double *direction,
                                             double tolerance,
                                             double *out);

uint32_t cadaclysm_blacksmith_project_points_to_solids(const struct CadaclysmBlacksmithSolid *const *solids,
                                                       size_t count,
                                                       const double *points,
                                                       size_t point_count,
                                                       const double *direction,
                                                       double tolerance,
                                                       double *out);

uint32_t cadaclysm_blacksmith_project_points_to_meshes(const struct CadaclysmBlacksmithTriangleMesh *const *meshes,
                                                       size_t count,
                                                       const double *points,
                                                       size_t point_count,
                                                       const double *direction,
                                                       double *out);

bool cadaclysm_blacksmith_triangle_mesh_sample_points(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                      uint32_t count,
                                                      uint32_t seed,
                                                      double *out);

uint32_t cadaclysm_blacksmith_profile_hatch_lines(const struct CadaclysmBlacksmithProfile *profile,
                                                  const char *pattern,
                                                  double angle,
                                                  double scale,
                                                  double *out);

uint32_t cadaclysm_blacksmith_ray_shoot(const struct CadaclysmBlacksmithSolid *const *solids,
                                        size_t count,
                                        const double *origin,
                                        const double *direction,
                                        uint32_t max_reflections,
                                        double tolerance,
                                        double *out);

struct CadaclysmBlacksmithIntersection *cadaclysm_blacksmith_nurbs_surface_intersect(const struct CadaclysmBlacksmithNurbsSurface *a,
                                                                                     const struct CadaclysmBlacksmithNurbsSurface *b,
                                                                                     double tolerance,
                                                                                     CadaclysmBlacksmithProgress progress,
                                                                                     void *user);

uint32_t cadaclysm_blacksmith_triangle_mesh_line_hits(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                      const double *origin,
                                                      const double *direction,
                                                      double t0,
                                                      double t1,
                                                      double *out);

uint32_t cadaclysm_blacksmith_triangle_mesh_polyline_hits(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                          const double *points,
                                                          size_t count,
                                                          double *out);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_triangle_mesh_plane_section(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                                                      const double *plane);

bool cadaclysm_blacksmith_triangle_mesh_contains(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                 const double *point,
                                                 double tolerance,
                                                 uint32_t *out);

bool cadaclysm_blacksmith_solid_point_inside(const struct CadaclysmBlacksmithSolid *solid,
                                             double tolerance,
                                             double *out);

uint32_t cadaclysm_blacksmith_triangle_mesh_topology_vertices(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                              double *out);

uint32_t cadaclysm_blacksmith_triangle_mesh_topology_vertex_of(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                               double *out);

uint32_t cadaclysm_blacksmith_triangle_mesh_topology_edges(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                           double *out);

uint32_t cadaclysm_blacksmith_triangle_mesh_edge_triangles(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                           uint32_t edge,
                                                           double *out);

uint32_t cadaclysm_blacksmith_triangle_mesh_naked_edges(const struct CadaclysmBlacksmithTriangleMesh *mesh,
                                                        double *out);

uint32_t cadaclysm_blacksmith_triangle_mesh_disjoint_count(const struct CadaclysmBlacksmithTriangleMesh *mesh);

bool cadaclysm_blacksmith_face_geometry(const struct CadaclysmBlacksmithSolid *solid,
                                        uint32_t face,
                                        double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_face_geometry_profile(const struct CadaclysmBlacksmithSolid *solid,
                                                                                 uint32_t face);

uint32_t cadaclysm_blacksmith_surface_intersect(int32_t kind_a,
                                                const double *a,
                                                int32_t kind_b,
                                                const double *b,
                                                double tolerance,
                                                double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_surface_intersect_curve(int32_t kind_a,
                                                                                   const double *a,
                                                                                   int32_t kind_b,
                                                                                   const double *b,
                                                                                   double tolerance,
                                                                                   uint32_t index);

bool cadaclysm_blacksmith_entity_distance(const struct CadaclysmBlacksmithSolid *a,
                                          uint32_t kind_a,
                                          uint32_t index_a,
                                          const struct CadaclysmBlacksmithSolid *b,
                                          uint32_t kind_b,
                                          uint32_t index_b,
                                          double tolerance,
                                          double *out);

bool cadaclysm_blacksmith_frame_at_angle(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t edge,
                                         double angle,
                                         int32_t face,
                                         double *out);

bool cadaclysm_blacksmith_frame_tangent(const struct CadaclysmBlacksmithSolid *solid,
                                        uint32_t face,
                                        const double *point,
                                        double *out);

bool cadaclysm_blacksmith_frame_through_edges(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t edge_a,
                                              uint32_t edge_b,
                                              double *out);

bool cadaclysm_blacksmith_frame_normal_to_edge(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t edge,
                                               double length,
                                               double *out);

bool cadaclysm_blacksmith_axis_of_face(const struct CadaclysmBlacksmithSolid *solid,
                                       uint32_t face,
                                       double *out);

bool cadaclysm_blacksmith_axis_of_edge(const struct CadaclysmBlacksmithSolid *solid,
                                       uint32_t edge,
                                       double *out);

bool cadaclysm_blacksmith_axis_of_planes(const double *a, const double *b, double *out);

bool cadaclysm_blacksmith_axis_normal(const struct CadaclysmBlacksmithSolid *solid,
                                      uint32_t face,
                                      const double *point,
                                      double *out);

bool cadaclysm_blacksmith_point_edge_edge(const struct CadaclysmBlacksmithSolid *solid,
                                          uint32_t edge_a,
                                          uint32_t edge_b,
                                          double tolerance,
                                          double *out);

bool cadaclysm_blacksmith_point_edge_plane(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t edge,
                                           const double *frame,
                                           double *out);

bool cadaclysm_blacksmith_point_three_planes(const double *a,
                                             const double *b,
                                             const double *c,
                                             double *out);

bool cadaclysm_blacksmith_point_centre(const struct CadaclysmBlacksmithSolid *solid,
                                       uint32_t edge,
                                       double *out);

uint32_t cadaclysm_blacksmith_solid_shell_count(const struct CadaclysmBlacksmithSolid *solid);

bool cadaclysm_blacksmith_solid_shell(const struct CadaclysmBlacksmithSolid *solid,
                                      uint32_t shell,
                                      double *out);

uint32_t cadaclysm_blacksmith_solid_shell_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t shell,
                                                double *out);

uint32_t cadaclysm_blacksmith_face_shell(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t face);

uint32_t cadaclysm_blacksmith_face_loop_count(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t face);

bool cadaclysm_blacksmith_face_loop(const struct CadaclysmBlacksmithSolid *solid,
                                    uint32_t face,
                                    uint32_t loop_index,
                                    double *out);

uint32_t cadaclysm_blacksmith_loop_coedges(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t face,
                                           uint32_t loop_index,
                                           double *out);

uint32_t cadaclysm_blacksmith_loop_edges(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t face,
                                         uint32_t loop_index,
                                         double *out);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_coedge_pcurve(const struct CadaclysmBlacksmithSolid *solid,
                                                                         uint32_t face,
                                                                         uint32_t loop_index,
                                                                         uint32_t coedge);

struct CadaclysmBlacksmithNurbsCurve *cadaclysm_blacksmith_coedge_curve(const struct CadaclysmBlacksmithSolid *solid,
                                                                        uint32_t face,
                                                                        uint32_t loop_index,
                                                                        uint32_t coedge);

uint32_t cadaclysm_blacksmith_edge_vertices(const struct CadaclysmBlacksmithSolid *solid,
                                            uint32_t edge,
                                            double *out);

uint32_t cadaclysm_blacksmith_vertex_edges(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t vertex,
                                           double *out);

bool cadaclysm_blacksmith_face_flags(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t face,
                                     double *out);

bool cadaclysm_blacksmith_edge_flags(const struct CadaclysmBlacksmithSolid *solid,
                                     uint32_t edge,
                                     double *out);

uint32_t cadaclysm_blacksmith_face_edges(const struct CadaclysmBlacksmithSolid *solid,
                                         uint32_t face,
                                         double *out);

uint32_t cadaclysm_blacksmith_face_adjacent_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                  uint32_t face,
                                                  double *out);

uint32_t cadaclysm_blacksmith_vertex_faces(const struct CadaclysmBlacksmithSolid *solid,
                                           uint32_t vertex,
                                           double *out);

uint32_t cadaclysm_blacksmith_coedge_partners(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t face,
                                              uint32_t loop_index,
                                              uint32_t coedge,
                                              double *out);

uint32_t cadaclysm_blacksmith_topology_collect(const struct CadaclysmBlacksmithSolid *solid,
                                               uint32_t what,
                                               uint32_t under,
                                               uint32_t index,
                                               double *out);

int32_t cadaclysm_blacksmith_faces_same_surface(const struct CadaclysmBlacksmithSolid *a,
                                                uint32_t face_a,
                                                const struct CadaclysmBlacksmithSolid *b,
                                                uint32_t face_b);

int32_t cadaclysm_blacksmith_faces_coincident(const struct CadaclysmBlacksmithSolid *a,
                                              uint32_t face_a,
                                              const struct CadaclysmBlacksmithSolid *b,
                                              uint32_t face_b);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_face_from_surface(int32_t kind,
                                                                        const double *surface,
                                                                        const struct CadaclysmBlacksmithNurbsCurve *const *loops,
                                                                        const uint32_t *loop_sizes,
                                                                        uint32_t loop_count,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_face_from_nurbs(const struct CadaclysmBlacksmithNurbsSurface *surface,
                                                                      const struct CadaclysmBlacksmithNurbsCurve *const *loops,
                                                                      const uint32_t *loop_sizes,
                                                                      uint32_t loop_count,
                                                                      double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_face_from_face(const struct CadaclysmBlacksmithSolid *solid,
                                                                     uint32_t face,
                                                                     const struct CadaclysmBlacksmithNurbsCurve *const *loops,
                                                                     const uint32_t *loop_sizes,
                                                                     uint32_t loop_count,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_edge_from(const struct CadaclysmBlacksmithNurbsCurve *curve,
                                                                double t0,
                                                                double t1);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_wire_from(const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                uint32_t count,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_from_faces(const struct CadaclysmBlacksmithSolid *const *sheets,
                                                                       uint32_t count,
                                                                       double tolerance);

struct CadaclysmBlacksmithNest *cadaclysm_blacksmith_nest(const struct CadaclysmBlacksmithProfile *const *profiles,
                                                          size_t count,
                                                          const uint32_t *quantities,
                                                          const int32_t *priorities,
                                                          double sheet_width,
                                                          double sheet_height,
                                                          uint32_t max_sheets,
                                                          double spacing,
                                                          double margin,
                                                          uint32_t rotations,
                                                          double resolution,
                                                          double tolerance);

uint32_t cadaclysm_blacksmith_nest_placement_count(const struct CadaclysmBlacksmithNest *n);

bool cadaclysm_blacksmith_nest_placement(const struct CadaclysmBlacksmithNest *n,
                                         uint32_t i,
                                         struct CadaclysmBlacksmithNestPlacement *out);

uint32_t cadaclysm_blacksmith_nest_unplaced_count(const struct CadaclysmBlacksmithNest *n);

bool cadaclysm_blacksmith_nest_unplaced(const struct CadaclysmBlacksmithNest *n,
                                        uint32_t i,
                                        uint32_t *out);

uint32_t cadaclysm_blacksmith_nest_sheet_count(const struct CadaclysmBlacksmithNest *n);

double cadaclysm_blacksmith_nest_sheet_utilisation(const struct CadaclysmBlacksmithNest *n,
                                                   uint32_t sheet);

double cadaclysm_blacksmith_nest_utilisation(const struct CadaclysmBlacksmithNest *n);

void cadaclysm_blacksmith_nest_free(struct CadaclysmBlacksmithNest *n);

struct CadaclysmBlacksmithStructure *cadaclysm_blacksmith_structure_new(double tolerance);

void cadaclysm_blacksmith_structure_free(struct CadaclysmBlacksmithStructure *s);

int32_t cadaclysm_blacksmith_structure_add_points(struct CadaclysmBlacksmithStructure *s,
                                                  const struct CadaclysmBlacksmithProfile *profile,
                                                  const double *line,
                                                  uint32_t anchor,
                                                  double offset_x,
                                                  double offset_y,
                                                  double rotation,
                                                  bool mirror,
                                                  const double *up,
                                                  const char *tag);

int32_t cadaclysm_blacksmith_structure_add_planes(struct CadaclysmBlacksmithStructure *s,
                                                  const struct CadaclysmBlacksmithProfile *profile,
                                                  const double *planes,
                                                  uint32_t anchor,
                                                  double offset_x,
                                                  double offset_y,
                                                  double rotation,
                                                  bool mirror,
                                                  const double *up,
                                                  const char *tag);

int32_t cadaclysm_blacksmith_structure_add_edge(struct CadaclysmBlacksmithStructure *s,
                                                const struct CadaclysmBlacksmithProfile *profile,
                                                const struct CadaclysmBlacksmithSolid *solid,
                                                uint32_t edge,
                                                uint32_t anchor,
                                                double offset_x,
                                                double offset_y,
                                                double rotation,
                                                bool mirror,
                                                const double *up,
                                                const char *tag);

int32_t cadaclysm_blacksmith_structure_add_sketch_line(struct CadaclysmBlacksmithStructure *s,
                                                       const struct CadaclysmBlacksmithProfile *profile,
                                                       const struct CadaclysmBlacksmithSketch *sketch,
                                                       uint32_t line,
                                                       const double *frame,
                                                       uint32_t anchor,
                                                       double offset_x,
                                                       double offset_y,
                                                       double rotation,
                                                       bool mirror,
                                                       const double *up,
                                                       const char *tag);

uint32_t cadaclysm_blacksmith_structure_member_count(const struct CadaclysmBlacksmithStructure *s);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_structure_member(const struct CadaclysmBlacksmithStructure *s,
                                                                       uint32_t i);

bool cadaclysm_blacksmith_structure_member_info(const struct CadaclysmBlacksmithStructure *s,
                                                uint32_t i,
                                                struct CadaclysmBlacksmithMemberInfo *out);

char *cadaclysm_blacksmith_structure_member_tag(const struct CadaclysmBlacksmithStructure *s,
                                                uint32_t i,
                                                uint32_t *source);

uint32_t cadaclysm_blacksmith_structure_corner_count(const struct CadaclysmBlacksmithStructure *s);

bool cadaclysm_blacksmith_structure_corner(const struct CadaclysmBlacksmithStructure *s,
                                           uint32_t i,
                                           struct CadaclysmBlacksmithStructureCorner *out);

bool cadaclysm_blacksmith_structure_corner_members(const struct CadaclysmBlacksmithStructure *s,
                                                   uint32_t i,
                                                   uint32_t *out);

bool cadaclysm_blacksmith_structure_set_corner(struct CadaclysmBlacksmithStructure *s,
                                               uint32_t i,
                                               uint32_t rule,
                                               int32_t top,
                                               double thickness,
                                               double offset,
                                               bool inward);

uint32_t cadaclysm_blacksmith_structure_body_count(const struct CadaclysmBlacksmithStructure *s);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_structure_body(const struct CadaclysmBlacksmithStructure *s,
                                                                     uint32_t i);

struct CadaclysmBlacksmithCutList *cadaclysm_blacksmith_structure_cut_list(const struct CadaclysmBlacksmithStructure *s,
                                                                           double tolerance);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_through(const double *xy,
                                                                        size_t count,
                                                                        uint32_t degree,
                                                                        bool closed,
                                                                        const double *start,
                                                                        const double *end);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_profile_fit(const double *xy,
                                                                    size_t count,
                                                                    uint32_t degree,
                                                                    double tolerance,
                                                                    double *out_error);

struct CadaclysmBlacksmithMedialAxis *cadaclysm_blacksmith_profile_medial_axis(const struct CadaclysmBlacksmithProfile *profile,
                                                                               double tolerance);

uint32_t cadaclysm_blacksmith_medial_axis_count(const struct CadaclysmBlacksmithMedialAxis *axis);

int32_t cadaclysm_blacksmith_medial_axis_branch_points(const struct CadaclysmBlacksmithMedialAxis *axis,
                                                       uint32_t branch,
                                                       double *out,
                                                       uint32_t capacity);

struct CadaclysmBlacksmithProfile *cadaclysm_blacksmith_medial_axis_branch_curve(const struct CadaclysmBlacksmithMedialAxis *axis,
                                                                                 uint32_t branch,
                                                                                 double *out_error);

void cadaclysm_blacksmith_medial_axis_free(struct CadaclysmBlacksmithMedialAxis *axis);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_draft_sheet(const struct CadaclysmBlacksmithProfile *profile,
                                                                  const double *frame,
                                                                  double angle,
                                                                  double length,
                                                                  const struct CadaclysmBlacksmithSolid *stop,
                                                                  double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_evolved(const struct CadaclysmBlacksmithProfile *spine,
                                                              const double *frame,
                                                              const struct CadaclysmBlacksmithProfile *profile,
                                                              bool closed,
                                                              uint32_t join,
                                                              double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_glue(const struct CadaclysmBlacksmithSolid *const *solids,
                                                           size_t count,
                                                           double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_compsolid(const struct CadaclysmBlacksmithSolid *const *solids,
                                                                size_t count,
                                                                double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_compound(const struct CadaclysmBlacksmithSolid *const *solids,
                                                               size_t count);

uint32_t cadaclysm_blacksmith_cell_count(const struct CadaclysmBlacksmithSolid *solid);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_cell(const struct CadaclysmBlacksmithSolid *solid,
                                                           uint32_t index);

struct CadaclysmBlacksmithCurveList *cadaclysm_blacksmith_curves_boolean(const struct CadaclysmBlacksmithSolid *solid,
                                                                         const struct CadaclysmBlacksmithNurbsCurve *const *curves,
                                                                         size_t count,
                                                                         uint32_t op,
                                                                         double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_make_periodic(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const double *period,
                                                                    const double *first,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_repeat(const struct CadaclysmBlacksmithSolid *solid,
                                                             const double *period,
                                                             const uint32_t *counts,
                                                             double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_with_property(const struct CadaclysmBlacksmithSolid *solid,
                                                                          const char *key,
                                                                          const char *value_json);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_without_property(const struct CadaclysmBlacksmithSolid *solid,
                                                                             const char *key);

char *cadaclysm_blacksmith_solid_properties(const struct CadaclysmBlacksmithSolid *solid);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_with_file_properties(const struct CadaclysmBlacksmithSolid *solid,
                                                                                 const char *pairs_json);

char *cadaclysm_blacksmith_materials(void);

char *cadaclysm_blacksmith_material(const char *name);

bool cadaclysm_blacksmith_define_material(const char *material_json);

bool cadaclysm_blacksmith_forget_material(const char *name);

bool cadaclysm_blacksmith_units_convert(double value,
                                        const char *from,
                                        const char *to,
                                        double *out);

bool cadaclysm_blacksmith_units_evaluate(const char *text, const char *unit, double *out);

char *cadaclysm_blacksmith_units_format(double value, const char *unit, int32_t precision);

char *cadaclysm_blacksmith_units_list(void);

char *cadaclysm_blacksmith_units_simplify(const char *unit);

bool cadaclysm_blacksmith_units_parse_value(const char *text, double *out);

char *cadaclysm_blacksmith_units_parse_unit(const char *text);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_flip_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                 const uint32_t *faces,
                                                                 size_t count);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer_two_distances(const struct CadaclysmBlacksmithSolid *solid,
                                                                            const uint32_t *edges,
                                                                            size_t count,
                                                                            uint32_t face,
                                                                            double distance,
                                                                            double distance_other,
                                                                            double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer_angle(const struct CadaclysmBlacksmithSolid *solid,
                                                                    const uint32_t *edges,
                                                                    size_t count,
                                                                    uint32_t face,
                                                                    double distance,
                                                                    double angle,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer_varying(const struct CadaclysmBlacksmithSolid *solid,
                                                                      const uint32_t *edges,
                                                                      size_t count,
                                                                      double distance_start,
                                                                      double distance_end,
                                                                      double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer_law(const struct CadaclysmBlacksmithSolid *solid,
                                                                  const uint32_t *edges,
                                                                  size_t count,
                                                                  const double *shares,
                                                                  const double *distances,
                                                                  size_t station_count,
                                                                  double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer_offset(const struct CadaclysmBlacksmithSolid *solid,
                                                                     const uint32_t *edges,
                                                                     size_t count,
                                                                     double offset,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer_vertex(const struct CadaclysmBlacksmithSolid *solid,
                                                                     uint32_t vertex,
                                                                     const double *distances,
                                                                     size_t distance_count,
                                                                     double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_chamfer_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                    uint32_t face_a,
                                                                    uint32_t face_b,
                                                                    double distance_a,
                                                                    double distance_b,
                                                                    double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_reset_tolerances(const struct CadaclysmBlacksmithSolid *solid);

int32_t cadaclysm_blacksmith_edge_is_tolerant(const struct CadaclysmBlacksmithSolid *solid,
                                              uint32_t edge,
                                              double threshold);

uint32_t cadaclysm_blacksmith_boolean_many(const struct CadaclysmBlacksmithSolid *const *targets,
                                           size_t target_count,
                                           const struct CadaclysmBlacksmithSolid *const *tools,
                                           size_t tool_count,
                                           uint32_t op,
                                           double tolerance,
                                           struct CadaclysmBlacksmithSolid **out);

bool cadaclysm_blacksmith_minimal_box(const struct CadaclysmBlacksmithSolid *solid,
                                      double accuracy,
                                      struct CadaclysmBlacksmithOrientedBox *out);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_delete_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                         const uint32_t *faces,
                                                                         size_t count,
                                                                         uint32_t mode,
                                                                         double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_move_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                       const uint32_t *faces,
                                                                       size_t count,
                                                                       const double *matrix,
                                                                       double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_scale_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                        const uint32_t *faces,
                                                                        size_t count,
                                                                        const double *matrix,
                                                                        double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_offset_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                         const uint32_t *faces,
                                                                         size_t count,
                                                                         double distance,
                                                                         double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_resize_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                         const uint32_t *faces,
                                                                         size_t count,
                                                                         double radius,
                                                                         double tolerance);

int32_t cadaclysm_blacksmith_solid_detect_features(const struct CadaclysmBlacksmithSolid *solid,
                                                   uint32_t kinds,
                                                   double max_size,
                                                   uint32_t *face_feature,
                                                   uint32_t *feature_kinds,
                                                   double *feature_sizes);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_label_blends(const struct CadaclysmBlacksmithSolid *solid,
                                                                         uint32_t kinds,
                                                                         double max_size);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_remove_features(const struct CadaclysmBlacksmithSolid *solid,
                                                                            uint32_t kinds,
                                                                            double max_size,
                                                                            double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_pattern_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                          const uint32_t *faces,
                                                                          size_t count,
                                                                          const double *transforms,
                                                                          size_t transform_count,
                                                                          double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_relate_faces(const struct CadaclysmBlacksmithSolid *solid,
                                                                         const uint32_t *faces,
                                                                         size_t count,
                                                                         uint32_t reference,
                                                                         uint32_t relation,
                                                                         double distance,
                                                                         const double *plane,
                                                                         double tolerance);

double cadaclysm_blacksmith_solid_face_dimension(const struct CadaclysmBlacksmithSolid *solid,
                                                 uint32_t kind,
                                                 uint32_t a,
                                                 uint32_t b);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_drive_dimension(const struct CadaclysmBlacksmithSolid *solid,
                                                                            uint32_t kind,
                                                                            const uint32_t *faces_a,
                                                                            size_t count_a,
                                                                            const uint32_t *faces_b,
                                                                            size_t count_b,
                                                                            double value,
                                                                            uint32_t side,
                                                                            double tolerance);

struct CadaclysmBlacksmithNurbsSurface *cadaclysm_blacksmith_solid_face_poles(const struct CadaclysmBlacksmithSolid *solid,
                                                                              uint32_t face,
                                                                              uint32_t degree_u,
                                                                              uint32_t degree_v,
                                                                              uint32_t spans_u,
                                                                              uint32_t spans_v);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_solid_move_face_poles(const struct CadaclysmBlacksmithSolid *solid,
                                                                            uint32_t face,
                                                                            uint32_t degree_u,
                                                                            uint32_t degree_v,
                                                                            uint32_t spans_u,
                                                                            uint32_t spans_v,
                                                                            const uint32_t *poles,
                                                                            const double *offsets,
                                                                            const double *weights,
                                                                            size_t count,
                                                                            uint32_t flags,
                                                                            double tolerance);

struct CadaclysmBlacksmithSolid *cadaclysm_blacksmith_wrap(const struct CadaclysmBlacksmithSolid *const *solids,
                                                           uint32_t count,
                                                           double offset,
                                                           double tolerance,
                                                           const double *planes,
                                                           uint32_t plane_count);

uint32_t cadaclysm_blacksmith_triangle_mesh_clash(const struct CadaclysmBlacksmithTriangleMesh *const *a,
                                                  uint32_t a_count,
                                                  const struct CadaclysmBlacksmithTriangleMesh *const *b,
                                                  uint32_t b_count,
                                                  double clearance,
                                                  double tolerance,
                                                  const uint32_t *allowed,
                                                  uint32_t allowed_count,
                                                  double *out);
]]
