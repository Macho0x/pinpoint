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

## Check the reference bundle

Run this command.

```sh
python3 scripts/reference_check.py
```

The last line is `reference_check: ok`.

The script reads no network and no ephemeris file. It recomputes the civil-time conversion, the `10^-18` day rounding, and the Gaia rectangular metres from the digits written in the script. It then checks that those integers are the ones stored in the Lean sources and quoted in [EXAMPLES.md](EXAMPLES.md).

The same three commands run in `.github/workflows/check.yml` on each push and pull request.
