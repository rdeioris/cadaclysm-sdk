//! A part document evaluated as a whole part in one call, with no document to manage: its bodies
//! with their solids, and as JSON its connectors, joints, the params asked for, the document's
//! `meta` and what did not evaluate. Also reachable as `cadaclysm_sdk::blacksmith::evaluate_part`.
//!
//! ```no_run
//! use cadaclysm_sdk::blacksmith::evaluate_part;
//!
//! let text = std::fs::read_to_string("cabinet.blacksmith")?;
//! let part = evaluate_part(&text, Some("frame only"), Some(r#"{"w": 800, "finish": "='black'"}"#), &["w"])?;
//! for body in &part.bodies {
//!     println!("{}: {} solids", body.name, body.solids.len());
//! }
//! println!("{}", part.json());
//! # Ok::<(), Box<dyn std::error::Error>>(())
//! ```
//!
//! The part is evaluated as a `component.instance` in a scratch host of the part's own units, so
//! its configuration, suppression, `part.include`s, `part.connector`s and `part.joint`s come out
//! as any host document would see them.

use std::ffi::CString;
use std::ptr;

use super::{api, c_text, fail, sys, text as c_str, Solid};
use crate::Result;

/// A body of an evaluated part: its name (an included part's bodies prefixed `prefix/`) and its
/// solids (and sheets), each a [`Solid`] of the caller's own.
#[derive(Debug)]
pub struct PartBody {
    pub name: String,
    pub solids: Vec<Solid>,
}

/// A part document evaluated ([`evaluate_part`]).
#[derive(Debug)]
pub struct PartEvaluation {
    /// The bodies, in the part's order.
    pub bodies: Vec<PartBody>,
    json: String,
}

impl PartEvaluation {
    /// The evaluation as JSON: `{"bodies": [{"name", "solids": n}], "connectors": [{"name",
    /// "frame"}], "joints": [{"child", "type", "frame", "range"}], "params": {name: value}, "meta":
    /// {app: data}, "errors": [{"id", "state", "message"}]}`. A frame is 12 numbers (origin, x,
    /// y, z axes) or null; a connector's is its first member's. A joint's `type` is `revolute`
    /// where the part gives none, its `range` in radians for an angle and the part's length unit
    /// for a travel. `errors` lists what did not evaluate: a known param that did not evaluate is
    /// there, not refused.
    pub fn json(&self) -> &str {
        &self.json
    }

    /// [`PartEvaluation::json`] as a `serde_json` value (the `serde_json` feature).
    #[cfg(feature = "serde_json")]
    pub fn json_value(&self) -> Result<serde_json::Value> {
        serde_json::from_str(&self.json).map_err(|e| crate::Error::new(format!("part_evaluation_json: {e}")))
    }
}

/// Part document `text` (a saved document, its linked sub-parts embedded) evaluated as a part:
/// under `configuration` (`None`: the document's active one), with `params` laid over its own
/// (`None`: none; else a JSON object as a `component.instance`'s `params` takes it: numbers,
/// lists and expressions such as `"=w * 2"`, so a text is quoted, `"='white'"`), reading back the
/// params `read` names. An error (`part_evaluate: ...`) for a text that does not load, an unknown
/// configuration or param, and a part that does not evaluate.
pub fn evaluate_part(text: &str, configuration: Option<&str>, params: Option<&str>, read: &[&str]) -> Result<PartEvaluation> {
    let api = api()?;
    let t = c_text("part_evaluate: text", text)?;
    let c = configuration.map(|c| c_text("part_evaluate: configuration", c)).transpose()?;
    let p = params.map(|p| c_text("part_evaluate: params", p)).transpose()?;
    let r = if read.is_empty() { None } else { Some(c_text("part_evaluate: read", &names_json(read))?) };
    let opt = |v: &Option<CString>| v.as_ref().map_or(ptr::null(), |v| v.as_ptr());
    let h = unsafe { (api.cadaclysm_blacksmith_part_evaluate)(t.as_ptr(), opt(&c), opt(&p), opt(&r)) };
    if h.is_null() {
        return Err(fail(api, "part_evaluate"));
    }
    let read_all = || -> Result<PartEvaluation> {
        let raw = unsafe { (api.cadaclysm_blacksmith_part_evaluation_json)(h) };
        if raw.is_null() {
            return Err(fail(api, "part_evaluation_json"));
        }
        let json = unsafe { c_str(raw) };
        unsafe { (api.cadaclysm_blacksmith_string_free)(raw) };
        let count = unsafe { (api.cadaclysm_blacksmith_part_evaluation_body_count)(h) };
        if count == sys::CADACLYSM_BLACKSMITH_NONE {
            return Err(fail(api, "part_evaluation_body_count"));
        }
        let mut bodies = Vec::with_capacity(count as usize);
        for b in 0..count {
            let raw = unsafe { (api.cadaclysm_blacksmith_part_evaluation_body_name)(h, b) };
            if raw.is_null() {
                return Err(fail(api, "part_evaluation_body_name"));
            }
            let name = unsafe { c_str(raw) };
            unsafe { (api.cadaclysm_blacksmith_string_free)(raw) };
            let n = unsafe { (api.cadaclysm_blacksmith_part_evaluation_solid_count)(h, b) };
            if n == sys::CADACLYSM_BLACKSMITH_NONE {
                return Err(fail(api, "part_evaluation_solid_count"));
            }
            let solids = (0..n)
                .map(|i| Solid::wrap(api, unsafe { (api.cadaclysm_blacksmith_part_evaluation_solid)(h, b, i) }, "part_evaluation_solid"))
                .collect::<Result<Vec<_>>>()?;
            bodies.push(PartBody { name, solids });
        }
        Ok(PartEvaluation { bodies, json })
    };
    let out = read_all();
    unsafe { (api.cadaclysm_blacksmith_part_evaluation_free)(h) };
    out
}

/// `names` as a JSON array of texts.
fn names_json(names: &[&str]) -> String {
    let mut out = String::from("[");
    for (i, n) in names.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        out.push('"');
        for ch in n.chars() {
            match ch {
                '"' => out.push_str("\\\""),
                '\\' => out.push_str("\\\\"),
                c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
                c => out.push(c),
            }
        }
        out.push('"');
    }
    out.push(']');
    out
}
