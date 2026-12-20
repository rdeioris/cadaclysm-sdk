//! Cancelling kernel calls: `CadaclysmCancel`, the token the `*_cancellable` methods take, and
//! `CadaclysmKernelTask`, a boolean run on a thread of its own that signals when it is over.
//! Spec: docs/superpowers/specs/2026-12-17-kernel-cancellation-design.md §5.

use std::sync::Arc;
use std::thread::JoinHandle;
use std::time::Duration;

use cadaclysm_sdk as sdk;
use cadaclysm_sdk::blacksmith as bs;
use godot::prelude::*;

use crate::blacksmith::CadaclysmSolid;
use crate::{fail, ok};

/// A kernel cancel token. Pass it to a `*_cancellable` method (`join_cancellable`,
/// `fillet_cancellable`, `mesh_cancellable`...) and `trigger()` it from anywhere -- another
/// thread, a button, a timer: the call stops at its next checkpoint and returns `null` (an empty
/// dictionary for `mass_cancellable`), its inputs unchanged, with `Cadaclysm.last_error()`
/// starting `cancelled` and `CadaclysmCancel.last_error_cancelled()` true. Once triggered it
/// stays triggered: make a new one for the next call.
///
/// ```gdscript
/// var cancel := CadaclysmCancel.new()
/// var task := CadaclysmKernelTask.boolean(a, "join", b, cancel)
/// task.finished.connect(func(solid): add_part(solid))
/// task.cancelled.connect(func(): print("stopped"))
/// # a Stop button: cancel.trigger(); then task.poll() each frame until it says done
/// ```
#[derive(GodotClass)]
#[class(base = RefCounted)]
pub struct CadaclysmCancel {
    token: Option<Arc<bs::Cancel>>,
}

#[godot_api]
impl IRefCounted for CadaclysmCancel {
    fn init(_base: Base<RefCounted>) -> Self {
        CadaclysmCancel { token: ok(bs::Cancel::new()).map(Arc::new) }
    }
}

#[godot_api]
impl CadaclysmCancel {
    /// A token that triggers itself `seconds` after now. `null` (the reason in
    /// `Cadaclysm.last_error()`) for a time that is not above zero.
    #[func]
    fn with_timeout(seconds: f64) -> Option<Gd<CadaclysmCancel>> {
        if !(seconds > 0.0 && seconds.is_finite()) {
            return fail(format!("CadaclysmCancel.with_timeout: {seconds} is not a time above zero"));
        }
        let token = ok(bs::Cancel::with_timeout(Duration::from_secs_f64(seconds)))?;
        Some(Gd::from_object(CadaclysmCancel { token: Some(Arc::new(token)) }))
    }

    /// Trigger it: the call it is armed for stops at its next checkpoint. From any thread.
    #[func]
    fn trigger(&self) {
        if let Some(token) = &self.token {
            token.trigger();
        }
    }

    /// Whether it has been triggered (or its timeout has passed).
    #[func]
    fn is_triggered(&self) -> bool {
        self.token.as_ref().is_some_and(|t| t.is_triggered())
    }

    /// Whether the last failure on this thread was a cancellation (`Cadaclysm.last_error()`
    /// says which call).
    #[func]
    fn last_error_cancelled() -> bool {
        crate::last_error_cancelled()
    }
}

impl CadaclysmCancel {
    /// The token, or `None` (and `last_error`) where the library could not make one.
    pub(crate) fn token(&self) -> Option<Arc<bs::Cancel>> {
        match &self.token {
            Some(token) => Some(Arc::clone(token)),
            None => fail("cancel: no token (the kernel library did not load)"),
        }
    }
}

/// How a task ended.
enum Outcome {
    Running,
    Done(Gd<CadaclysmSolid>),
    Cancelled(String),
    Failed(String),
}

/// A boolean on a thread of its own, cancellable, that says when it is over by signal:
/// `finished(solid)`, `cancelled()` or `failed(message)`, emitted from `poll()` (or `wait()`) on
/// the thread that calls it -- call `poll()` each frame from `_process`, say. The inputs are
/// copied before the thread starts, so they stay usable (and unchanged) meanwhile.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmKernelTask {
    base: Base<RefCounted>,
    cancel: Gd<CadaclysmCancel>,
    worker: Option<JoinHandle<sdk::Result<bs::Solid>>>,
    outcome: Outcome,
    told: bool,
}

#[godot_api]
impl CadaclysmKernelTask {
    /// The boolean finished: its result.
    #[signal]
    fn finished(solid: Gd<CadaclysmSolid>);
    /// The token was triggered while it ran: no result, the inputs unchanged.
    #[signal]
    fn cancelled();
    /// The kernel refused it: the reason.
    #[signal]
    fn failed(message: GString);

    /// Start `a` `operation` (`"join"`, `"cut"` or `"common"`) `b` on a thread of its own, under
    /// `cancel` (null: a token of its own, `cancel_token`). `null` for an unknown operation or a
    /// closed solid, the reason in `Cadaclysm.last_error()`.
    #[func]
    fn boolean(
        a: Gd<CadaclysmSolid>,
        operation: GString,
        b: Gd<CadaclysmSolid>,
        cancel: Option<Gd<CadaclysmCancel>>,
        #[opt(default = 0.05)] tolerance: f64,
    ) -> Option<Gd<CadaclysmKernelTask>> {
        let op = operation.to_string();
        if !matches!(op.as_str(), "join" | "cut" | "common") {
            return fail(format!("CadaclysmKernelTask.boolean: operation '{op}' is not join, cut or common"));
        }
        let cancel = cancel.unwrap_or_else(CadaclysmCancel::new_gd);
        let token = cancel.bind().token()?;
        // copies: a solid may be used on one thread at a time, and the caller keeps its own
        let a = a.bind().copied()?;
        let b = b.bind().copied()?;
        let worker = std::thread::spawn(move || {
            token.run(|| match op.as_str() {
                "join" => a.join(&b, tolerance),
                "cut" => a.cut(&b, tolerance),
                _ => a.common(&b, tolerance),
            })
        });
        Some(Gd::from_init_fn(|base| CadaclysmKernelTask { base, cancel, worker: Some(worker), outcome: Outcome::Running, told: false }))
    }

    /// The token this task runs under.
    #[func]
    fn get_cancel_token(&self) -> Gd<CadaclysmCancel> {
        self.cancel.clone()
    }

    /// Trigger the task's token.
    #[func]
    fn cancel(&self) {
        self.cancel.bind().trigger();
    }

    /// Whether the thread is over; the first time it is, its signal is emitted. Never blocks.
    #[func(gd_self)]
    fn poll(mut this: Gd<Self>) -> bool {
        let done = this.bind_mut().settle(false);
        if done {
            Self::tell(this);
        }
        done
    }

    /// Wait for the thread, emit its signal (the first time), and return whether it finished
    /// with a result.
    #[func(gd_self)]
    fn wait(mut this: Gd<Self>) -> bool {
        this.bind_mut().settle(true);
        Self::tell(this.clone());
        matches!(this.bind().outcome, Outcome::Done(_))
    }

    /// The result, once `finished`; null before, or when cancelled or failed.
    #[func]
    fn result(&self) -> Option<Gd<CadaclysmSolid>> {
        match &self.outcome {
            Outcome::Done(solid) => Some(solid.clone()),
            _ => None,
        }
    }

    /// Whether it ended cancelled.
    #[func]
    fn is_cancelled(&self) -> bool {
        matches!(self.outcome, Outcome::Cancelled(_))
    }

    /// Why it was cancelled or failed; "" otherwise.
    #[func]
    fn error(&self) -> GString {
        match &self.outcome {
            Outcome::Cancelled(m) | Outcome::Failed(m) => GString::from(m.as_str()),
            _ => GString::new(),
        }
    }
}

impl CadaclysmKernelTask {
    /// Collect the thread's answer when it is there (`block`: wait for it). Whether it is over.
    fn settle(&mut self, block: bool) -> bool {
        let Some(worker) = self.worker.take_if(|w| block || w.is_finished()) else {
            return self.worker.is_none();
        };
        self.outcome = match worker.join() {
            Ok(Ok(solid)) => Outcome::Done(CadaclysmSolid::wrap(solid)),
            Ok(Err(e)) if e.is_cancelled() => Outcome::Cancelled(e.message().to_string()),
            Ok(Err(e)) => Outcome::Failed(e.message().to_string()),
            Err(_) => Outcome::Failed("the task's thread panicked".to_string()),
        };
        true
    }

    /// Emit the outcome's signal once, with no borrow of the task held (a handler may call it).
    fn tell(mut this: Gd<Self>) {
        let signal = {
            let mut task = this.bind_mut();
            if task.told || matches!(task.outcome, Outcome::Running) {
                return;
            }
            task.told = true;
            match &task.outcome {
                Outcome::Done(solid) => ("finished", vec![solid.to_variant()]),
                Outcome::Cancelled(_) => ("cancelled", vec![]),
                Outcome::Failed(m) => ("failed", vec![GString::from(m.as_str()).to_variant()]),
                Outcome::Running => unreachable!(),
            }
        };
        this.upcast_mut::<Object>().emit_signal(signal.0, &signal.1);
    }
}
