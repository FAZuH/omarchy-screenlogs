This replies to the [Medium, unbounded clipboard receive](https://github.com/omacom/omarchy-plugin-marketplace/issues/14456#issuecomment-6881017964) finding on Screenlogs 0.1.6 (commit `3045125cdc6fa21a44b445f92d8c5e16e4fdce2a`, plugin `fazuh.screenlogs`, repository `FAZuH/omarchy-screenlogs`).

## What changed

At the reviewed commit, editable settings fields let a clipboard owner trigger an uncapped receive without a paste. All settings inputs now stay read-only until clicked. The active-hours text fields became hour and minute steppers behind a toggle. The directory field is capped at 1024 characters. The config keys keep their HH:MM or empty semantics.

## Verification

`node test.mjs` reports 208 checks pass and 0 fail. With a 200 MiB (mebibytes) clipboard payload, the old settings window grew about 461 MB. After the fix, the inputs are read-only at rest. A separate shell-wide reader outside this plugin remains. The fix is not yet published.

Verification against a published fix is pending.
