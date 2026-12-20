// Expression -- the kernel's expression language on its own -- at parity with the Python
// reference's test_expression_values_names_and_spans in test_cadaclysm_blacksmith.py: a value
// against an environment, the unit, the names, each refusal's span (and one with none), the
// handle's lifetime. The language's own correctness is the kernel's tests' job. Needs the kernel
// library; the exit code is the verdict.
//
//     cadaclysm_expression_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cstdint>
#include <cstdio>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Expression;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

using Span = std::optional<std::pair<std::uint32_t, std::uint32_t>>;

static std::string shown(const Span& span) {
    return span ? "(" + std::to_string(span->first) + ", " + std::to_string(span->second) + ")" : "none";
}

// A refusal whose whole text and span are known.
template <class T>
static void refused_at(const Result<T>& r, const std::string& message, const Span& span, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    check(r.error().message == message, what + ": refused with \"" + r.error().message + "\", wanted \"" + message + "\"");
    check(r.error().span == span, what + ": span " + shown(r.error().span) + ", wanted " + shown(span));
}

static void value_is(const Result<std::string>& r, const std::string& want, const std::string& what) {
    if (!r) {
        check(false, what + ": refused, " + r.error().message);
        return;
    }
    check(r.value() == want, what + ": " + r.value() + ", wanted " + want);
}

// 1
static Result<void> values_the_unit_and_the_names() {
    CADACLYSM_TRY(x, Expression::parse("w + 600 mm"));
    value_is(x.evaluate(R"({"w": 400})"), "1000", "w + 600 mm");
    CADACLYSM_TRY(metre, Expression::parse("1 m"));
    value_is(metre.evaluate(), "1000", "no environment, lengths in mm");
    CADACLYSM_TRY(in_m, Expression::parse("1 m", "m"));
    value_is(in_m.evaluate(""), "1", "lengths in m");
    CADACLYSM_TRY(racks, Expression::parse("racks.kw"));
    value_is(racks.evaluate(R"({"racks": [{"kw": 40}, {"kw": 12}]})"), "[40, 12]", "a path maps over a list");
    CADACLYSM_TRY(rack, Expression::parse("u * 44.45 mm + base"));
    CADACLYSM_TRY(names, rack.names());
    check(names == std::vector<std::string>{"u", "base"}, "names");
    const char* want[] = {"100", "144.45", "188.9"};
    for (int u = 0; u < 3; ++u) {
        value_is(rack.evaluate(R"({"u": )" + std::to_string(u) + R"(, "base": 100})"), want[u], "u = " + std::to_string(u));
    }
    return {};
}

// 2
static Result<void> refusals_carry_their_span() {
    refused_at(Expression::parse("1 + * 2"), "expression_parse: expected a value, found `*`", std::make_pair(4u, 5u), "parse");
    CADACLYSM_TRY(ab, Expression::parse("a + b * 2"));
    refused_at(ab.evaluate(R"({"a": 1})"), "expression_evaluate: unknown name `b`", std::make_pair(4u, 5u), "unknown name");
    CADACLYSM_TRY(zero, Expression::parse("1 / 0"));
    refused_at(zero.evaluate(), "expression_evaluate: division by zero", std::nullopt, "no place");
    // Every other refusal has no span.
    check(!cadaclysm::Error{"x"}.span, "an Error's span is nullopt by default");
    return {};
}

// 3
static Result<void> lifetime() {
    CADACLYSM_TRY(x, Expression::parse("a * 2"));
    Expression moved = std::move(x);
    check(x.closed() && !moved.closed(), "a move hands the handle over");
    refused_at(x.evaluate(), "expression: closed", std::nullopt, "a moved-from expression");
    moved.close();
    moved.close();
    check(moved.closed(), "close() twice");
    refused_at(moved.evaluate(), "expression: closed", std::nullopt, "evaluate after close");
    refused_at(moved.names(), "expression: closed", std::nullopt, "names after close");
    for (int k = 0; k < 2000; ++k) {   // no leak: each parse and value is freed as it goes
        CADACLYSM_TRY(y, Expression::parse("a * 2"));
        CADACLYSM_TRY(v, y.evaluate(R"({"a": 1})"));
        if (v != "2") {
            check(false, "a * 2 at " + std::to_string(k) + ": " + v);
            break;
        }
    }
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
    struct Test {
        const char* name;
        Result<void> (*run)();
    };
    const Test tests[] = {
        {"values_the_unit_and_the_names", values_the_unit_and_the_names},
        {"refusals_carry_their_span", refusals_carry_their_span},
        {"lifetime", lifetime},
    };
    for (const Test& t : tests) {
        int before = failures;
        Result<void> outcome = t.run();
        if (!outcome) {
            std::fprintf(stderr, "FAIL: %s: %s\n", t.name, outcome.error().message.c_str());
            ++failures;
        }
        std::printf("%s %s\n", failures == before ? "ok  " : "FAIL", t.name);
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("expression: ok\n");
    return 0;
}
