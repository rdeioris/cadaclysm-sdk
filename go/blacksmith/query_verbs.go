package blacksmith

// The Q twins: each takes a Query where the verb it is named for takes face or edge ids (a list
// from All, a single id from One), resolves it on the verb's own solid, and calls that verb. A
// query of the wrong entity is refused naming the verb ("shell: needs a query of faces, not
// edges"). Verbs that take both faces and edges take an IDs for each side; the rest of the
// verbs keep ids, and a caller writes q.AllOn(s) or q.OneOn(s) for them.

func idsOrNone(x IDs, s *Solid, want QueryEntity, what string) ([]int, error) {
	if x == nil {
		return nil, nil
	}
	return x.idsOn(s, want, what)
}

// FilletQ is Fillet with the edges a query picks (on this solid).
func (s *Solid) FilletQ(edges Query, radius, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet")
	if err != nil {
		return nil, err
	}
	return s.Fillet(ids, radius, tolerance)
}

// FilletVaryingQ is FilletVarying with the edges a query picks (on this solid).
func (s *Solid) FilletVaryingQ(edges Query, radius, radiusEnd, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_varying")
	if err != nil {
		return nil, err
	}
	return s.FilletVarying(ids, radius, radiusEnd, tolerance)
}

// FilletLawQ is FilletLaw with the edges a query picks (on this solid).
func (s *Solid) FilletLawQ(edges Query, law []LawStation, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_law")
	if err != nil {
		return nil, err
	}
	return s.FilletLaw(ids, law, tolerance)
}

// FilletChordQ is FilletChord with the edges a query picks (on this solid).
func (s *Solid) FilletChordQ(edges Query, chord, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_chord")
	if err != nil {
		return nil, err
	}
	return s.FilletChord(ids, chord, tolerance)
}

// FilletShapedQ is FilletShaped with the edges a query picks (on this solid).
func (s *Solid) FilletShapedQ(edges Query, radius float64, shape FilletShape, rho, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_shaped")
	if err != nil {
		return nil, err
	}
	return s.FilletShaped(ids, radius, shape, rho, tolerance)
}

// FilletSetbackQ is FilletSetback with the edges a query picks (on this solid).
func (s *Solid) FilletSetbackQ(edges Query, radius, setback, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_setback")
	if err != nil {
		return nil, err
	}
	return s.FilletSetback(ids, radius, setback, tolerance)
}

// FilletPartialQ is FilletPartial with the edges a query picks (on this solid).
func (s *Solid) FilletPartialQ(edges Query, radius, startOffset, endOffset, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_partial")
	if err != nil {
		return nil, err
	}
	return s.FilletPartial(ids, radius, startOffset, endOffset, tolerance)
}

// FilletRunOutQ is FilletRunOut with the edges a query picks (on this solid).
func (s *Solid) FilletRunOutQ(edges Query, radius, startOffset, endOffset, runOut, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_run_out")
	if err != nil {
		return nil, err
	}
	return s.FilletRunOut(ids, radius, startOffset, endOffset, runOut, tolerance)
}

// FilletRadiusEndQ is FilletRadiusEnd with the edges a query picks (on this solid).
func (s *Solid) FilletRadiusEndQ(edges Query, radius float64, radiusEnd *float64, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet")
	if err != nil {
		return nil, err
	}
	return s.FilletRadiusEnd(ids, radius, radiusEnd, tolerance)
}

// ChamferQ is Chamfer with the edges a query picks (on this solid).
func (s *Solid) ChamferQ(edges Query, distance, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "chamfer")
	if err != nil {
		return nil, err
	}
	return s.Chamfer(ids, distance, tolerance)
}

// ChamferVaryingQ is ChamferVarying with the edges a query picks (on this solid).
func (s *Solid) ChamferVaryingQ(edges Query, distanceStart, distanceEnd, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "chamfer_varying")
	if err != nil {
		return nil, err
	}
	return s.ChamferVarying(ids, distanceStart, distanceEnd, tolerance)
}

// ChamferLawQ is ChamferLaw with the edges a query picks (on this solid).
func (s *Solid) ChamferLawQ(edges Query, law []ChamferStation, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "chamfer_law")
	if err != nil {
		return nil, err
	}
	return s.ChamferLaw(ids, law, tolerance)
}

// ChamferOffsetQ is ChamferOffset with the edges a query picks (on this solid).
func (s *Solid) ChamferOffsetQ(edges Query, offset, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "chamfer_offset")
	if err != nil {
		return nil, err
	}
	return s.ChamferOffset(ids, offset, tolerance)
}

// EdgesColouredPickedQ is EdgesColouredPicked with the edges a query picks (on this solid).
func (s *Solid) EdgesColouredPickedQ(edges Query, r, g, b float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "edges_coloured")
	if err != nil {
		return nil, err
	}
	return s.EdgesColouredPicked(ids, r, g, b)
}

// EdgesColouredPickedTextQ is EdgesColouredPickedText with the edges a query picks (on this solid).
func (s *Solid) EdgesColouredPickedTextQ(edges Query, colour string) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "edges_coloured")
	if err != nil {
		return nil, err
	}
	return s.EdgesColouredPickedText(ids, colour)
}

// BodyDraftQ is BodyDraft with the edges a query picks (on this solid).
func (s *Solid) BodyDraftQ(edges Query, pull [3]float64, above, below, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "body_draft")
	if err != nil {
		return nil, err
	}
	return s.BodyDraft(ids, pull, above, below, tolerance)
}

// ShellQ is Shell with the faces a query picks (on this solid).
func (s *Solid) ShellQ(thickness float64, open Query, tolerance float64) (*Solid, error) {
	ids, err := open.idsOn(s, QueryFaces, "shell")
	if err != nil {
		return nil, err
	}
	return s.Shell(thickness, ids, tolerance)
}

// ShellVariedQ is ShellVaried with the open faces and the faces given their own walls picked by
// queries (on this solid); the faces query's ids come ascending, thicknesses[i] for the i-th.
func (s *Solid) ShellVariedQ(thickness float64, open Query, faces Query, thicknesses []float64, tolerance float64) (*Solid, error) {
	ids, err := open.idsOn(s, QueryFaces, "shell_varied")
	if err != nil {
		return nil, err
	}
	walls, err := faces.idsOn(s, QueryFaces, "shell_varied")
	if err != nil {
		return nil, err
	}
	return s.ShellVaried(thickness, ids, walls, thicknesses, tolerance)
}

// DraftQ is Draft with the faces a query picks (on this solid).
func (s *Solid) DraftQ(faces Query, plane Frame, angle, tolerance float64) (*Solid, error) {
	ids, err := faces.idsOn(s, QueryFaces, "draft")
	if err != nil {
		return nil, err
	}
	return s.Draft(ids, plane, angle, tolerance)
}

// DraftTwoSidedQ is DraftTwoSided with the faces a query picks (on this solid).
func (s *Solid) DraftTwoSidedQ(faces Query, plane Frame, above, below, tolerance float64) (*Solid, error) {
	ids, err := faces.idsOn(s, QueryFaces, "draft_two_sided")
	if err != nil {
		return nil, err
	}
	return s.DraftTwoSided(ids, plane, above, below, tolerance)
}

// PushPullFacesQ is PushPullFaces with the faces a query picks (on this solid).
func (s *Solid) PushPullFacesQ(faces Query, distance, tolerance float64) (*Solid, error) {
	ids, err := faces.idsOn(s, QueryFaces, "push_pull")
	if err != nil {
		return nil, err
	}
	return s.PushPullFaces(ids, distance, tolerance)
}

// DropFacesQ is DropFaces with the faces a query picks (on this solid).
func (s *Solid) DropFacesQ(faces Query) (*Solid, error) {
	ids, err := faces.idsOn(s, QueryFaces, "drop_faces")
	if err != nil {
		return nil, err
	}
	return s.DropFaces(ids)
}

// PushPullQ is PushPull with the face a query picks (on this solid).
func (s *Solid) PushPullQ(face Query, distance, tolerance float64) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "push_pull")
	if err != nil {
		return nil, err
	}
	return s.PushPull(id, distance, tolerance)
}

// FaceFrameQ is FaceFrame with the face a query picks (on this solid).
func (s *Solid) FaceFrameQ(face Query) (Frame, error) {
	id, err := face.oneOn(s, QueryFaces, "face_frame")
	if err != nil {
		return Frame{}, err
	}
	return s.FaceFrame(id)
}

// ColouredFaceQ is ColouredFace with the face a query picks (on this solid).
func (s *Solid) ColouredFaceQ(face Query, r, g, b float64) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "coloured")
	if err != nil {
		return nil, err
	}
	return s.ColouredFace(id, r, g, b)
}

// ColouredFaceTextQ is ColouredFaceText with the face a query picks (on this solid).
func (s *Solid) ColouredFaceTextQ(face Query, colour string) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "coloured")
	if err != nil {
		return nil, err
	}
	return s.ColouredFaceText(id, colour)
}

// OffsetFaceQ is OffsetFace with the face a query picks (on this solid).
func (s *Solid) OffsetFaceQ(face Query, distance, tolerance float64) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "offset_face")
	if err != nil {
		return nil, err
	}
	return s.OffsetFace(id, distance, tolerance)
}

// WithDatumQ is WithDatum with the face a query picks (on this solid).
func (s *Solid) WithDatumQ(face Query, label string) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "with_datum")
	if err != nil {
		return nil, err
	}
	return s.WithDatum(id, label)
}

// ThreadQ is Thread with the face a query picks (on this solid).
func (s *Solid) ThreadQ(face Query, size string, opts ThreadOptions) (*Solid, ThreadReport, error) {
	id, err := face.oneOn(s, QueryFaces, "thread")
	if err != nil {
		return nil, ThreadReport{}, err
	}
	return s.Thread(id, size, opts)
}

// ThreadToolQ is ThreadTool with the face a query picks (on this solid).
func (s *Solid) ThreadToolQ(face Query, size string, opts ThreadOptions) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "thread_tool")
	if err != nil {
		return nil, err
	}
	return s.ThreadTool(id, size, opts)
}

// CosmeticThreadQ is CosmeticThread with the face a query picks (on this solid).
func (s *Solid) CosmeticThreadQ(face Query, size string, opts ThreadOptions) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "cosmetic_thread")
	if err != nil {
		return nil, err
	}
	return s.CosmeticThread(id, size, opts)
}

// FilletAsymmetricQ is FilletAsymmetric with the edges an IDs (a Query or an IDList) and the face a
// query (which must pick one).
func (s *Solid) FilletAsymmetricQ(edges IDs, face Query, distance, distanceOther, tolerance float64) (*Solid, error) {
	ids, err := idsOrNone(edges, s, QueryEdges, "fillet_asymmetric")
	if err != nil {
		return nil, err
	}
	id, err := face.oneOn(s, QueryFaces, "fillet_asymmetric")
	if err != nil {
		return nil, err
	}
	return s.FilletAsymmetric(ids, id, distance, distanceOther, tolerance)
}

// FilletEllipticalQ is FilletElliptical with the edges an IDs (a Query or an IDList) and the face a
// query (which must pick one).
func (s *Solid) FilletEllipticalQ(edges IDs, face Query, distance, distanceOther, tolerance float64) (*Solid, error) {
	ids, err := idsOrNone(edges, s, QueryEdges, "fillet_elliptical")
	if err != nil {
		return nil, err
	}
	id, err := face.oneOn(s, QueryFaces, "fillet_elliptical")
	if err != nil {
		return nil, err
	}
	return s.FilletElliptical(ids, id, distance, distanceOther, tolerance)
}

// FilletLawExprQ is FilletLawExpr with the edges a query picks (on this solid).
func (s *Solid) FilletLawExprQ(edges Query, expression string, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_law_expr")
	if err != nil {
		return nil, err
	}
	return s.FilletLawExpr(ids, expression, tolerance)
}

// FilletAsymmetricEdgesQ is FilletAsymmetric with the edges a query and the face a plain id.
func (s *Solid) FilletAsymmetricEdgesQ(edges Query, face int, distance, distanceOther, tolerance float64) (*Solid, error) {
	ids, err := edges.idsOn(s, QueryEdges, "fillet_asymmetric")
	if err != nil {
		return nil, err
	}
	return s.FilletAsymmetric(ids, face, distance, distanceOther, tolerance)
}

// HoleQ is Hole with opts.Face (the face an extent that ends on a face ends on) a query that must
// pick one face.
func (s *Solid) HoleQ(points [][3]float64, diameter float64, opts HoleOptions, face Query) (*Solid, HoleReport, error) {
	id, err := face.oneOn(s, QueryFaces, "hole")
	if err != nil {
		return nil, HoleReport{}, err
	}
	opts.Face = &id
	return s.Hole(points, diameter, opts)
}

// HoleToolQ is HoleTool with opts.Face a query that must pick one face.
func (s *Solid) HoleToolQ(points [][3]float64, diameter float64, opts HoleOptions, face Query) (*Solid, error) {
	id, err := face.oneOn(s, QueryFaces, "hole_tool")
	if err != nil {
		return nil, err
	}
	opts.Face = &id
	return s.HoleTool(points, diameter, opts)
}

// WithDimensionQ is WithDimension with the faces and edges each an IDs (a Query, an IDList, or nil).
func (s *Solid) WithDimensionQ(typ string, faces, edges IDs, originCount int, value float64, lower, upper *float64) (*Solid, error) {
	f, err := idsOrNone(faces, s, QueryFaces, "with_dimension")
	if err != nil {
		return nil, err
	}
	e, err := idsOrNone(edges, s, QueryEdges, "with_dimension")
	if err != nil {
		return nil, err
	}
	return s.WithDimension(typ, f, e, originCount, value, lower, upper)
}

// WithToleranceQ is WithTolerance with the faces and edges each an IDs.
func (s *Solid) WithToleranceQ(typ string, faces, edges IDs, value float64, datums, modifiers []string) (*Solid, error) {
	f, err := idsOrNone(faces, s, QueryFaces, "with_tolerance")
	if err != nil {
		return nil, err
	}
	e, err := idsOrNone(edges, s, QueryEdges, "with_tolerance")
	if err != nil {
		return nil, err
	}
	return s.WithTolerance(typ, f, e, value, datums, modifiers)
}

// WithNoteQ is WithNote with the faces and edges each an IDs.
func (s *Solid) WithNoteQ(faces, edges IDs, text string) (*Solid, error) {
	f, err := idsOrNone(faces, s, QueryFaces, "with_note")
	if err != nil {
		return nil, err
	}
	e, err := idsOrNone(edges, s, QueryEdges, "with_note")
	if err != nil {
		return nil, err
	}
	return s.WithNote(f, e, text)
}

// WrapCurveQ is WrapCurve with the face a query picks (on this solid).
func (s *Solid) WrapCurveQ(face Query, curve *NurbsCurve, opts WrapOptions) (*NurbsCurve, WrapReport, error) {
	id, err := face.oneOn(s, QueryFaces, "wrap_curve")
	if err != nil {
		return nil, WrapReport{}, err
	}
	return s.WrapCurve(id, curve, opts)
}

// WrapProfilesQ is WrapProfiles with the face a query picks (on this solid).
func (s *Solid) WrapProfilesQ(face Query, profiles []*Profile, opts WrapOptions) (*Solid, WrapReport, error) {
	id, err := face.oneOn(s, QueryFaces, "wrap_profiles")
	if err != nil {
		return nil, WrapReport{}, err
	}
	return s.WrapProfiles(id, profiles, opts)
}

// ScribeQ is Scribe with the face a query picks (on this solid).
func (s *Solid) ScribeQ(face Query, curves []*NurbsCurve, opts WrapOptions) (*Solid, WrapReport, error) {
	id, err := face.oneOn(s, QueryFaces, "scribe")
	if err != nil {
		return nil, WrapReport{}, err
	}
	return s.Scribe(id, curves, opts)
}

// EmbossQ is Emboss with the face a query picks (on this solid).
func (s *Solid) EmbossQ(face Query, profiles []*Profile, height float64, opts EmbossOptions) (*Solid, EmbossReport, error) {
	id, err := face.oneOn(s, QueryFaces, "emboss")
	if err != nil {
		return nil, EmbossReport{}, err
	}
	return s.Emboss(id, profiles, height, opts)
}

// EmbossToolQ is EmbossTool with the face a query picks (on this solid).
func (s *Solid) EmbossToolQ(face Query, profiles []*Profile, height float64, opts EmbossOptions) (*Solid, WrapReport, error) {
	id, err := face.oneOn(s, QueryFaces, "emboss_tool")
	if err != nil {
		return nil, WrapReport{}, err
	}
	return s.EmbossTool(id, profiles, height, opts)
}

// HoleStackQ is HoleStack with opts.Face a query that must pick one face.
func (s *Solid) HoleStackQ(points [][3]float64, near, far []HoleElement, opts HoleStackOptions, face Query) (*Solid, StackReport, error) {
	id, err := face.oneOn(s, QueryFaces, "hole_stack")
	if err != nil {
		return nil, StackReport{}, err
	}
	opts.Face = &id
	return s.HoleStack(points, near, far, opts)
}
