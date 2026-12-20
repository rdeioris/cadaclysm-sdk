// Cancelling kernel calls: blacksmith::Cancel armed around a heavy call, triggered from its
// progress callback, beforehand or by a timeout -- the call fails with an Error whose
// `cancelled` is true and its inputs are unchanged; an untriggered token changes nothing.
// Built twice: as C++17, and as C++20 for the std::stop_token overloads. The exit code is
// the verdict.
//
//     cadaclysm_cancel_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <chrono>
#include <cstdio>
#include <string>
#include <thread>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Cancel;
using bs::Solid;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

template <class T>
static void cancelled(const Result<T>& r, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a cancellation, but the call succeeded");
        return;
    }
    check(r.error().is_cancelled(), what + ": not cancelled: " + r.error().message);
    check(r.error().message.compare(0, 9, "cancelled") == 0, what + ": message " + r.error().message);
}

static double volume(const Solid& s) {
    Result<bs::Mass> m = s.mass(1e-4);
    return m ? m->volume : -1.0;
}

static Result<void> run() {
    CADACLYSM_TRY(a, Solid::sphere(10));
    CADACLYSM_TRY(ball, Solid::sphere(10));
    CADACLYSM_TRY(b, ball.translate(8, 0, 0));
    const double va = volume(a), vb = volume(b);
    CADACLYSM_TRY(plain, a.join(b));
    const double joined = volume(plain);
    check(joined > va, "the plain join is bigger than one sphere");

    // Triggered from the boolean's own progress callback.
    {
        Cancel cancel;
        check(!cancel.triggered(), "a new token is not triggered");
        int reports = 0;
        Result<Solid> r = a.join(b, cancel, bs::DEFAULT_TOLERANCE, [&](std::string_view, std::size_t, std::size_t) {
            ++reports;
            cancel.trigger();
        });
        cancelled(r, "join triggered from progress");
        check(reports > 0, "the join reported progress");
        check(cancel.triggered(), "the token stays triggered");
        check(volume(a) == va && volume(b) == vb, "the inputs are unchanged");
        // The thread is disarmed after: the same join, no token, succeeds.
        Result<Solid> again = a.join(b);
        check(again.ok() && volume(*again) == joined, "a join after the cancelled one");
        // A plain refusal is not a cancellation.
        Result<Solid> bad = Solid::sphere(-1);
        check(!bad.ok() && !bad.error().is_cancelled(), "a refusal is not cancelled");
    }

    // Triggered before the call: every overload fails as cancelled.
    {
        Cancel cancel;
        cancel.trigger();
        cancelled(a.cut(b, cancel), "cut");
        cancelled(a.common(b, cancel), "common");
        cancelled(a.mesh(cancel, 0.5), "mesh");
        cancelled(a.mass(cancel), "mass");
        cancelled(a.closest(b, cancel), "closest");
        cancelled(cancel.run([&] { return a.join(b); }), "run");
        check(volume(a) == va, "the input is unchanged");
    }

    // An untriggered token gives the same result.
    {
        Cancel cancel;
        Result<Solid> r = a.join(b, cancel);
        check(r.ok() && volume(*r) == joined, "an untriggered token joins the same");
        Result<bs::Mass> m = a.mass(cancel, 1e-4);
        check(m.ok() && m->volume == va, "an untriggered token measures the same");
        check(!cancel.triggered(), "still untriggered");
    }

    // A timeout triggers the token.
    {
        Cancel timed(0.01);
        std::this_thread::sleep_for(std::chrono::milliseconds(50));
        check(timed.triggered(), "a timeout triggers the token");
        Cancel moved(std::move(timed));
        check(moved.triggered() && timed.raw() == nullptr, "a moved token");
    }

    // A document evaluation.
    {
        CADACLYSM_TRY(doc, bs::Document::make("mm"));
        CADACLYSM_TRY_VOID(doc.apply(R"({"op": "add", "node": {"id": "a", "kind": "solid.sphere", "r": 10}})"));
        CADACLYSM_TRY_VOID(doc.apply(R"({"op": "add", "node": {"id": "b", "kind": "solid.sphere", "r": 10, "at": [8, 0, 0]}})"));
        CADACLYSM_TRY_VOID(doc.apply(R"({"op": "add", "node": {"id": "j", "kind": "solid.join", "solids": ["a", "b"]}})"));
        Cancel cancel;
        cancelled(doc.evaluate_with([&](std::string_view, std::string_view, std::size_t, std::size_t) { cancel.trigger(); }, cancel),
                  "document evaluation triggered from progress");
        Result<std::string> resumed = doc.evaluate();
        check(resumed.ok() && resumed->find("\"error\"") == std::string::npos, "a later evaluation resumes");
    }

#if CADACLYSM_STOP_TOKEN
    {
        std::stop_source source;
        Result<Solid> r = a.join(b, source.get_token(), bs::DEFAULT_TOLERANCE,
                                 [&](std::string_view, std::size_t, std::size_t) { source.request_stop(); });
        cancelled(r, "join stopped through a stop_token");
        std::stop_source idle;
        Result<Solid> same = a.join(b, idle.get_token());
        check(same.ok() && volume(*same) == joined, "an unstopped stop_token joins the same");
        std::stop_source early;
        early.request_stop();
        cancelled(a.mesh(early.get_token(), 0.5), "mesh with a stop already requested");
        std::printf("stop_token overloads checked\n");
    }
#endif
    return {};
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "FAIL: license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    Result<void> outcome = run();
    if (!outcome) {
        std::fprintf(stderr, "FAIL: %s\n", outcome.error().message.c_str());
        return 1;
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("cancel: ok\n");
    return 0;
}
