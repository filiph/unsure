## 0.6.0

- Add **napkin** calculations: multi-statement input of `variable = formula`
  assignments (separated by `;` or newlines) followed by a final expression,
  e.g. `revenue = 50~80K; cost = 20~50K; revenue - cost`
  (new `NapkinParser` and `Napkin` classes in `package:unsure`)
- Napkin variables are sampled once per Monte Carlo iteration and reused
  across all references, so correlated expressions stay correlated:
  `x = 10~20; x - x` is exactly `0`
- Add math functions: `abs`, `exp`, `log`/`ln`, `log10`, `sqrt`, `sin`, `cos`,
  `tan`, `floor`, `ceil`, `round`, and multi-argument `min(a, b)` / `max(a, b)`
- Add built-in constants `pi`, `tau`, `e`
- CLI reads the calculation from arguments or stdin (e.g. a heredoc), prints
  just the final result by default, and gains `-v`/`--verbose` to show the
  state of every assigned variable
- CLI parse errors now print a caret (`^`) at the exact failure position and
  exit with a non-zero code
- Fix stochastic formulas that evaluate to a single number (e.g. `0 * 10~20`
  or `10~10`): provably deterministic terms are now evaluated directly, and
  zero-variance simulation results are reported as a degenerate distribution
  instead of crashing when rendering the histogram
- Fix `x+-0` (zero-spread range) not being auto-converted to the plain value
- Migrate the web example to Jaspr, and make `x` work as multiplication in the
  web UI again

## 0.5.0

- Upgrade SDK constraint to Dart 3 (`>=3.14.0-0 <4.0.0`)
- Upgrade dependencies: `petitparser` to `^7.1.0`, `t_stats` to `^4.0.0`, `lints` to `^6.0.0`
- Adopt modern linter recommendations and super parameters

## 0.4.0

- BRAKING: `x~y` (read: range from `x` to `y`) now means 
  "flat distribution from x to y". Every value between `x` and `y` is as likely
  to be emitted.
- For normal distribution, you can now use `x+-d`, which puts the mean at `x`,
  and the 95% (2 sigma) bounds at distance `d` from `x`.

## 0.3.0

- Introduce variables: a formula can point to a previously parsed formula
- Add `%`, `K` and `M` postfixes (for things like `20%`, `20~30K`, and so on)
- BREAKING: you now have to instantiate a `FormulaParser`
  before parsing formulas. This is to allow the parser to recognize variables.
- BREAKING: `x` and `X` no longer work for multiplication, to avoid confusion
  with variables (which are often named something like `x`)
- Allow using unicode symbols for multiplication (×, ·) and division (÷)
- Weed out `dynamic` from the code

## 0.2.0

- Migrate to null safety

## 0.1.2

- Allow installing `unsure` with `pub global activate unsure`
- Fix crash if the CLI `unsure` tool is called without a formula

## 0.1.1

- Loosened Dart SDK constraints
- Wrote a better description for the package

## 0.1.0

- Initial version
