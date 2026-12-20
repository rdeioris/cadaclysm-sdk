# Structured diagnostics (docs/superpowers/specs/2026-12-17-kernel-cancellation-design.md 6):
# CadaclysmSolid.check_diagnostics and CadaclysmScene.diagnostic_entries, as Python's and the C
# ABI's own tests check them. (The extension binds no document, so Document.diagnostics is not here.)
extends "res://test/suite.gd"

func entry_of(e: Dictionary) -> Array:
	return [e["level"], e["code"], e["message"], Array(e["faces"]).map(func(v): return int(v)), Array(e["edges"]).map(func(v): return int(v)), Array(e["nodes"])]

func row_of(d: CadaclysmDiagnostic) -> Array:
	return [d.level, d.code, d.message, Array(d.faces), Array(d.edges), Array(d.nodes)]

func test_a_thin_slab_check_gives_its_four_slivers_as_warnings_with_their_faces():
	var thin := CadaclysmSolid.cuboid(4, 4, 0.01)
	var found: Array = thin.check(null, "", 0.05)
	var report: CadaclysmDiagnostics = thin.check_diagnostics(null, "", 0.05)
	ok(report != null, Cadaclysm.last_error())
	eq(report.size(), found.size())
	var entries: Array = report.entries
	var faces := {}
	var slivers := 0
	for i in entries.size():
		var d: CadaclysmDiagnostic = entries[i]
		if d.code != "sliver_face":
			continue
		slivers += 1
		var f: CadaclysmFinding = found[i]
		eq(d.level, "warning")
		eq(f.kind, "sliver_face")
		eq(Array(d.faces), [f.index])
		eq(d.edges.size(), 0)
		eq(d.nodes.size(), 0)
		ok(d.message.begins_with("sliver_face: the first solid, face %d" % f.index), d.message)
		faces[f.index] = true
	eq(slivers, 4, str(entries))
	eq(faces.size(), 4, "four distinct faces")
	# the JSON round-trips to the same entries
	var parsed = JSON.parse_string(report.json)
	eq(parsed.size(), entries.size())
	for i in entries.size():
		eq(entry_of(parsed[i]), row_of(entries[i]))
	eq(row_of(report.entry(0)), row_of(entries[0]))
	eq(report.entry(entries.size()), null)
	# the same refusals as check
	eq(thin.check_diagnostics(null, "", -1.0), null)
	eq(Cadaclysm.last_error(), "check: tolerance must be positive and finite")

func test_an_open_sheet_checked_for_a_cut_gives_open_errors():
	var sheet := CadaclysmSolid.cuboid(2, 2, 2).delete_faces([0], "open")
	ok(sheet != null, Cadaclysm.last_error())
	var report: CadaclysmDiagnostics = sheet.check_diagnostics(CadaclysmSolid.cuboid(1, 1, 1), "cut", 1e-3)
	ok(report != null, Cadaclysm.last_error())
	var opened := 0
	for d in report.entries:
		if d.code == "open":
			opened += 1
			eq(d.level, "error")
			eq(d.faces.size(), 1)
	ok(opened > 0, report.json)

func test_a_reader_scene_gives_one_entry_per_diagnostic_with_its_text():
	var ply := "ply\nformat ascii 1.0\nelement vertex 3\nproperty float x\nproperty float y\nproperty float z\n" \
		+ "element face 2\nproperty list uchar int vertex_indices\nelement tristrips 1\nproperty list int int vertex_indices\n" \
		+ "end_header\n0 0 0\n1 0 0\n0 1 0\n3 0 1 2\n3 0 1 9\n3 0 1 2\n"
	var scene := CadaclysmScene.open_bytes(ply.to_utf8_buffer(), "ply", {})
	ok(scene != null, Cadaclysm.last_error())
	var lines: PackedStringArray = scene.diagnostics
	var entries: Array = scene.diagnostic_entries
	ok(lines.size() >= 2, str(lines))
	eq(entries.size(), lines.size())
	var codes := {}
	for i in entries.size():
		var e: CadaclysmDiagnostic = entries[i]
		eq(e.message, lines[i])
		ok(e.level == "info" or e.level == "warning", e.level)
		eq([e.faces.size(), e.edges.size(), e.nodes.size()], [0, 0, 0])
		codes[e.code] = true
	ok(codes.has("unread") and codes.has("dropped"), str(codes.keys()))
