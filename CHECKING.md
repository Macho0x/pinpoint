# Check the Pinpoint package

You need Lean 4.36.0 and Python 3. The file `lean-toolchain` names the Lean version. Run both commands from the repository root.

## Build the theorems

Run this command.

```sh
lake build
```

The build prints `Build completed successfully`.

## Measure the binary64 ticks

Run this command.

```sh
python3 scripts/float_ticks.py
```

The last line is `float_ticks: ok`.

The same two commands run in `.github/workflows/check.yml` on each push and pull request.
