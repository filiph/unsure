# unsure CLI & LLM Calculator Roadmap

This document outlines the strategic roadmap for evolving `unsure` into the de facto command-line calculation tool for LLM agents (replacing the standard `python3 -c "..."` invocation) while retaining its unique probabilistic Monte Carlo foundation.

---

## 1. Prototype Milestone (Completed)

- [x] **Multi-Statement Napkin Execution**: Semicolon (`;`) and newline separated assignments (`var = formula`).
- [x] **Correlated Variable Sampling**: Joint Monte Carlo evaluation where named variables are sampled once per simulation iteration and held constant across all downstream references within that sample.
- [x] **Bare Final Expressions**: Trailing unassigned expression (e.g., `a = 10; b = 20; a + b`) evaluated as the final return value.
- [x] **Stdin / Heredoc Support**: `unsure << 'EOF'` piping support for multi-line calculation scratchpads.
- [x] **Token-Efficient Default Output**: Minimal scalar / range output by default without conversational padding or ASCII art.
- [x] **Verbose Variable Inspection**: `--verbose` (`-v`) flag to inspect all intermediate variable states.
- [x] **Standard Math Functions**: `abs`, `min`, `max`, `exp`, `log` (ln), `log10`, `floor`, `ceil`, `round`, `sqrt`, `sin`, `cos`, `tan`.
- [x] **Mathematical Constants**: `pi`, `tau`, `e`.
- [x] **Actionable Error Reporting**: Formatted parse failures with caret pointers (`^`) and non-zero exit codes.

---

## 2. Near-Term Milestones (v0.6.0 – v0.8.0)

### A. Probability Queries & Comparison Operators
Enable LLMs to query likelihoods directly without post-processing:
```bash
$ unsure "revenue = 50~80K; cost = 20~50K; revenue - cost > 0"
Probability: 86.4% (864,120 / 1,000,000 samples)
```
- **Syntax**: Support top-level boolean operators (`>`, `<`, `>=`, `<=`, `==`, `!=`).
- **Output**: Formatted percentage probability, positive sample count, total iterations, and confidence margin.

### B. Deterministic Seeds & Iteration Controls
Essential for reproducible automated agent testing, benchmarks, and CI/CD:
```bash
$ unsure --seed 42 --iterations 100000 "10~20 + 5+-1"
```
- `--seed <int>`: Injects a deterministic seed into the random number generator.
- `-n`, `--iterations <int>`: Configures simulation sample depth (e.g., `10000` for speed, `1000000` for high-precision tails).

### C. JSON & Structured Agent Output Mode
Eliminates ambiguity for automated agents parsing distribution statistics:
```bash
$ unsure --json "x = 10~20; y = 5+-1; x * y"
```
```json
{
  "is_stochastic": true,
  "mean": 75.02,
  "median": 74.88,
  "std_dev": 15.34,
  "ci_95": [46.12, 105.88],
  "ci_99": [38.20, 116.42],
  "percentiles": {
    "p5": 50.12,
    "p25": 63.45,
    "p50": 74.88,
    "p75": 85.90,
    "p95": 101.24
  },
  "variables": {
    "x": { "mean": 15.0, "ci_95": [10.25, 19.75] },
    "y": { "mean": 5.0, "ci_95": [3.04, 6.96] }
  }
}
```

### D. Grammar Precedence & Range Suffix Refinements
- **Range Suffix Normalization**: Allow `50k~80k` and `50K~1M` by treating prefix/postfix units consistently around range operators (`~`, `+-`).
- **Negative Number Ranges**: Clarify unary minus precedence in expressions like `-10~-2` and `10~-5`.
- **Scientific Notation**: Add native support for `1e6`, `2.5e-3`, `1e9`.

---

## 3. Medium-Term Milestones (v0.9.0 – v1.0.0)

### A. Frictionless Distribution & Packaging
Ensure zero-friction installation in Docker sandboxes and developer environments:
- **Homebrew Formula**: `brew install filiph/tap/unsure` or Homebrew Core.
- **Standalone Native AOT Binaries**: Precompiled GitHub Releases for:
  - macOS ARM64 / x86_64
  - Linux x86_64 / AArch64 (musl/glibc static)
  - Windows x86_64
- **Pub Distribution**: `dart pub global activate unsure`.

### B. Agent Ecosystem Integration (SKILL.md & MCP)
- **`SKILL.md`**: Pre-built agent skill document detailing `unsure` usage, syntax cheat sheet (`~`, `+-`, `%`, `k`, `M`), and error recovery examples for Claude Code, Junie, Cursor, and Windsurf.
- **Model Context Protocol (MCP) Server**: Lightweight standalone MCP server wrapping `unsure` with tools:
  - `unsure_calculate`: Evaluates formula or napkin script.
  - `unsure_probability`: Evaluates a comparative inequality.

---

## 4. Long-Term Explorations (Inspirations from `qalc` / `numbat`)

- **Physical Constants**: Support fundamental constants (`c`, `G`, `h`, `hbar`, `k_B`, `N_A`).
- **Unit Conversions & Arithmetic**: Light dimensional analysis (e.g. `100 USD to EUR`, `5 km / 2 h in mph`, `100 MB / 10 Mbps`).
- **Compound Percentage Offsets**: Support natural percentage additions like `100 + 20%` (= `120`).
- **Reverse Napkin Interoperability**: Enable the `napkin` web scratchpad (`~/dev/napkin`) to consume `package:unsure`'s `NapkinParser` as its primary evaluation backend.
