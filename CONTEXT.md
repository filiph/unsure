# Unsure Domain Context

A probabilistic calculator that evaluates mathematical expressions with uncertain inputs and presents probability distributions.

## Language

**Formula**:
A mathematical expression evaluated either deterministically or through Monte Carlo simulation.
_Avoid_: Expression, calculation string

**Stochastic Formula**:
A **Formula** containing uncertain inputs that cannot be statically proven deterministic, requiring Monte Carlo simulation to evaluate.
_Avoid_: Random formula, unsure expression

**Deterministic Formula**:
A **Formula** whose output is provably invariant (either containing only exact scalar values or through algebraic identities that eliminate uncertainty), evaluated directly without simulation.
_Avoid_: Exact formula, static formula

**Provably Deterministic Term**:
An AST node or expression that guarantees an invariant output regardless of the stochasticity of its child sub-expressions (e.g., `0 * x`, `1 ^ x`, or `N~N`).
_Avoid_: Constant sub-expression, folded node

**Result**:
The statistical summary of evaluating a **Formula**, containing confidence intervals, percentiles, and distribution metadata.
_Avoid_: Output, calculation value

**Degenerate Distribution**:
A statistical outcome from a **Stochastic Formula** where all simulation samples yield the exact same value (zero variance), resulting in a scalar **Result**, suppressed **Probability Histogram**, and concise **Percentiles** summary.
_Avoid_: Flat distribution, constant output

**Probability Histogram**:
A textual visualization of outcome frequencies across partitioned value bands of a **Result**.
_Avoid_: Chart, frequency plot

**Percentiles**:
A set of values at specific sample percentage ranks across the distribution of a **Result**.
_Avoid_: Quantiles, percentile table

**Napkin**:
A multi-statement calculation composed of sequential **Assignments** and an optional final **Formula**, evaluated either deterministically or through joint Monte Carlo simulation.
_Avoid_: Script, document, notebook

**Assignment**:
A named statement (`variable = formula`) within a **Napkin** that binds an identifier to a **Formula** evaluated once per simulation iteration.
_Avoid_: Equation, declaration, definition

**Correlated Variable**:
A named variable in a **Napkin** whose sampled value is fixed per Monte Carlo iteration across all downstream references within that sample.
_Avoid_: Linked variable, shared draw

## Example Dialogue

Dev: "When the user writes `revenue = 100~200; cost = 50~80; profit = revenue - cost; margin = profit / revenue`, does `revenue` get drawn twice in `margin = profit / revenue`?"
Domain Expert: "No, `revenue` is a **Correlated Variable** in the **Napkin**. Within each Monte Carlo sample iteration, `revenue` is sampled once and held invariant across both `profit` and `margin`. Therefore, `profit` and `revenue` remain strictly correlated across the joint distribution."
