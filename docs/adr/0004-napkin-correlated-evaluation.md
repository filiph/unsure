# Multi-Statement Napkin Execution and Correlated Variable Sampling

To support chain-of-thought calculation scripts and serve as an LLM-friendly CLI calculator replacing `python3 -c`, `unsure` introduces multi-statement **Napkin** parsing and execution.

1. **Per-Iteration Variable Sampling**: In a **Napkin**, each named **Assignment** (`var = formula`) is evaluated in dependency order once per Monte Carlo simulation iteration. The sampled value is bound and memoized for the duration of that iteration across all downstream formula references. This guarantees that correlated variables (e.g. `margin = (revenue - cost) / revenue`) maintain statistical correlation rather than drawing independent random numbers per AST occurrence.
2. **Grammar & Free-form Interoperability**: Input can be separated by semicolons (`;`) or newlines. Statements that match `identifier = formula` are parsed as assignments. In multi-line inputs, non-assignment lines act as ignored comments, except that a final unassigned expression is parsed as the concluding formula.
3. **Layered Architecture**: `NapkinParser` and `Napkin` layer above `FormulaParser`, managing variable environments and joint simulation loops without complicating single-formula AST parsing.
4. **Token-Efficient Minimal Default Output**: The CLI defaults to emitting only the final scalar or distribution result without ANSI padding or conversational text, while `--verbose` (`-v`) emits the state of all assigned variables.

## Considered Options

- **Macro / Resample on Reference**: Re-evaluating variable ASTs on every reference was simpler to implement but broke mathematical correctness for expressions like `x = 10~20; x - x`, which would evaluate to `-10~10` instead of `0`.
- **Replacing FormulaParser Entirely**: Merging single-formula evaluation into a monolithic Napkin parser would complicate lightweight embedded usages in the web UI. A layered approach retains modularity.
