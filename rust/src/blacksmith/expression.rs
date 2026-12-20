//! The expression language on its own, with no document: a text parsed once, then evaluated
//! against any number of environments given as JSON. Also reachable as `cadaclysm_sdk::expr`.
//!
//! ```no_run
//! use cadaclysm_sdk::expr::{self, Expression};
//!
//! // One-off:
//! assert_eq!(expr::evaluate("w + 600 mm", r#"{"w": 400}"#)?, "1000");
//!
//! // Parsed once, evaluated per rack:
//! let x = Expression::parse("if(rack.kw > 30, 'liquid', 'air')", "mm")?;
//! for kw in [40, 12] {
//!     println!("{}", x.evaluate(&format!(r#"{{"rack": {{"kw": {kw}}}}}"#))?);
//! }
//! # Ok::<(), cadaclysm_sdk::expr::ExpressionError>(())
//! ```
//!
//! The language is a document's: numbers with units (`3 mm`, `30 deg`), `+ - * / % ^`,
//! comparisons, `and`/`or`/`not`, texts, lists `[a, b]`, records `{k: v}`, indexing `x[0]` and
//! `r['k']`, paths `rack.width`, and the functions (`if`, `filter`, `sum`, `len`, `min`, `max`,
//! `range`, `zip`, `text`, ...). An environment is a JSON object of names to values:
//!
//! - a number is free: it counts as a length in the parse's unit wherever it meets one, and as a
//!   plain number elsewhere;
//! - a text is only text (`"3 mm"` is no quantity, `"=1+1"` no expression);
//! - an object is a record, its keys in the text's order; a list is a list;
//! - a `null` name or field is as if it were not there; a `null` in a list is refused.
//!
//! A path walks records, a step over a list taking that field of every item (`racks.kw` is every
//! rack's `kw`). The value comes back as JSON text: numbers in the parse's unit (lengths), radians
//! (angles) or base units (`kg`, `s`), with no unit attached.
//!
//! An [`ExpressionError`] says where it is: [`ExpressionError::span`] is the character range of
//! the text it is about -- where the parser stopped, or the name an evaluation could not read.

use std::ffi::{c_char, CString};
use std::fmt;
use std::ptr::NonNull;

use super::{api, c_text, sys, text};
use crate::Error;
use sys::Api;

/// What went wrong, and where in the text.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ExpressionError {
    message: String,
    span: Option<(usize, usize)>,
}

impl ExpressionError {
    /// The library's words, as it gave them (`expression_parse: unknown function `frob``).
    pub fn message(&self) -> &str {
        &self.message
    }

    /// The part of the text the error is about, as character (not byte) indices
    /// `start..end`: the character or token the parser stopped at (`start == end` at the end of
    /// the text), or the first place the text reads the name an evaluation could not. `None`
    /// where it is about no one place (`division by zero`, a bad environment).
    pub fn span(&self) -> Option<(usize, usize)> {
        self.span
    }

    /// [`ExpressionError::span`] as byte indices into `text`, for slicing it.
    pub fn byte_span(&self, text: &str) -> Option<(usize, usize)> {
        let (a, b) = self.span?;
        let byte = |c: usize| text.char_indices().nth(c).map_or(text.len(), |(i, _)| i);
        Some((byte(a), byte(b)))
    }
}

impl fmt::Display for ExpressionError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.message)
    }
}

impl std::error::Error for ExpressionError {}

impl From<Error> for ExpressionError {
    fn from(e: Error) -> ExpressionError {
        ExpressionError { message: e.message().to_string(), span: None }
    }
}

impl From<ExpressionError> for Error {
    fn from(e: ExpressionError) -> Error {
        Error::new(e.message)
    }
}

/// The kernel's reason for the last failure, with the place `at` holds.
fn failed(api: &Api, at: [u32; 2], what: &str) -> ExpressionError {
    let reason = unsafe { text((api.cadaclysm_blacksmith_last_error)()) };
    let span = (at[0] != sys::CADACLYSM_BLACKSMITH_NONE).then_some((at[0] as usize, at[1] as usize));
    ExpressionError { message: if reason.is_empty() { what.to_string() } else { reason }, span }
}

/// A text the caller gave, NUL refused.
fn c_arg(what: &str, value: &str) -> Result<CString, ExpressionError> {
    c_text(what, value).map_err(ExpressionError::from)
}

/// Owned JSON text from the library.
unsafe fn take_text(api: &Api, raw: *mut c_char) -> String {
    let out = text(raw);
    (api.cadaclysm_blacksmith_string_free)(raw);
    out
}

/// An expression parsed once, to be evaluated against many environments.
pub struct Expression {
    handle: NonNull<sys::CadaclysmBlacksmithExpression>,
    api: &'static Api,
}

// SAFETY: the handle is the parsed tree alone, made by `expression_parse` and never written after
// it -- every other call takes it `const` (the C source: "it may be evaluated from any number of
// threads at once") -- so it may be freed from whichever thread holds it and read from several.
unsafe impl Send for Expression {}
unsafe impl Sync for Expression {}

impl Drop for Expression {
    fn drop(&mut self) {
        unsafe { (self.api.cadaclysm_blacksmith_expression_free)(self.handle.as_ptr()) }
    }
}

impl fmt::Debug for Expression {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "Expression(names {:?})", self.names().unwrap_or_default())
    }
}

impl Expression {
    /// `text` (an `=` in front optional) parsed with lengths in `unit` (`mm`, `cm`, `m`, `in`,
    /// `ft`): `3 m` in `mm` is 3000. An error, with its span, for a text that does not parse and
    /// an unknown unit.
    pub fn parse(text: &str, unit: &str) -> Result<Expression, ExpressionError> {
        let api = api()?;
        let (t, u) = (c_arg("expression_parse: text", text)?, c_arg("expression_parse: unit", unit)?);
        let mut at = [sys::CADACLYSM_BLACKSMITH_NONE; 2];
        let raw = unsafe { (api.cadaclysm_blacksmith_expression_parse)(t.as_ptr(), u.as_ptr(), at.as_mut_ptr()) };
        NonNull::new(raw).map(|handle| Expression { handle, api }).ok_or_else(|| failed(api, at, "expression_parse"))
    }

    /// The value against `env` -- a JSON object of names to values, or `""` for none -- as JSON
    /// text. An error, with the span of the name it is about where there is one, for an unknown
    /// name or field, an `env` that is not a JSON object, and the language's own refusals.
    pub fn evaluate(&self, env: &str) -> Result<String, ExpressionError> {
        let api = self.api;
        let env = c_arg("expression_evaluate: env", env)?;
        let mut at = [sys::CADACLYSM_BLACKSMITH_NONE; 2];
        let raw = unsafe { (api.cadaclysm_blacksmith_expression_evaluate)(self.handle.as_ptr(), env.as_ptr(), at.as_mut_ptr()) };
        if raw.is_null() {
            return Err(failed(api, at, "expression_evaluate"));
        }
        Ok(unsafe { take_text(api, raw) })
    }

    /// The names the expression reads -- bare names and paths' heads (`rack` of `rack.width`) --
    /// each once, in the order the text first reads them: what an environment must hold.
    pub fn names(&self) -> Result<Vec<String>, ExpressionError> {
        let api = self.api;
        let raw = unsafe { (api.cadaclysm_blacksmith_expression_names)(self.handle.as_ptr()) };
        if raw.is_null() {
            return Err(failed(api, [sys::CADACLYSM_BLACKSMITH_NONE; 2], "expression_names"));
        }
        Ok(json_texts(&unsafe { take_text(api, raw) }))
    }

    /// [`Expression::evaluate`] over `serde_json` values (the `serde_json` feature).
    #[cfg(feature = "serde_json")]
    pub fn evaluate_value(&self, env: &serde_json::Value) -> Result<serde_json::Value, ExpressionError> {
        let json = self.evaluate(&env.to_string())?;
        serde_json::from_str(&json).map_err(|e| ExpressionError { message: format!("expression_evaluate: {e}"), span: None })
    }
}

/// `text` evaluated once against `env` (a JSON object, or `""`), lengths in `mm`: parse and
/// evaluate in one. For the same text many times, keep an [`Expression`].
pub fn evaluate(text: &str, env: &str) -> Result<String, ExpressionError> {
    Expression::parse(text, "mm")?.evaluate(env)
}

/// [`evaluate`] over `serde_json` values (the `serde_json` feature).
#[cfg(feature = "serde_json")]
pub fn evaluate_value(text: &str, env: &serde_json::Value) -> Result<serde_json::Value, ExpressionError> {
    Expression::parse(text, "mm")?.evaluate_value(env)
}

/// The texts of a JSON array of texts as the library writes it (`["a","b"]`), escapes read.
fn json_texts(json: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut chars = json.chars();
    while let Some(c) = chars.next() {
        if c != '"' {
            continue;
        }
        let mut s = String::new();
        while let Some(c) = chars.next() {
            match c {
                '"' => break,
                '\\' => match chars.next() {
                    Some('n') => s.push('\n'),
                    Some('t') => s.push('\t'),
                    Some('r') => s.push('\r'),
                    Some('u') => {
                        let hex: String = chars.by_ref().take(4).collect();
                        if let Some(ch) = u32::from_str_radix(&hex, 16).ok().and_then(char::from_u32) {
                            s.push(ch);
                        }
                    }
                    Some(other) => s.push(other),
                    None => break,
                },
                other => s.push(other),
            }
        }
        out.push(s);
    }
    out
}
