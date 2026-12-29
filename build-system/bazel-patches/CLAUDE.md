# Patches to external repositories

`MODULE.bazel` applies the patches for registry modules. The patch for the local `rules_apple` submodule is applied
temporarily by Make.py during an explicitly unsigned device build.

## `xctestrunner-collect-test-diagnostics.patch`

rules_apple's `ios_test_runner` drives xcodebuild through xctestrunner, which passes `-collect-test-diagnostics=never`.
xcodebuild reads that `=` spelling as a build setting and silently ignores it (`-collect-test-diagnostics=bogus` is
accepted; `-collect-test-diagnostics bogus` is rejected), so diagnostics stay `on-failure` and every failing run ends in
`simctl diagnose -l -b --timeout=600 …`, which can hold the run for up to 10 minutes after its last test (and the
timeout stops while the Mac sleeps). The patch passes the flag and its value as two arguments. An xctestrunner bump that
no longer matches the patch fails the build rather than quietly bringing the stall back.

**If a failing run still stalls after its `Test Suite … failed` line:** `pgrep -fl "simctl diagnose"`. A hit means the
patch is not in effect; killing that process is safe (it only collects logs) and the run returns at once with its real
result. Scripts that call xcodebuild themselves pass `-collect-test-diagnostics never`, as two arguments.

## `xctestrunner-expected-failures.patch`

After the tests, xctestrunner copies the attachments of every test with a failure out of the result bundle
(`xcresult_util._ExposeAttachments`). A test whose failures were all expected (`XCTExpectFailure`) is among them, and its
`activitySummaries` can have no `_values`: the runner raised `KeyError: '_values'` and the target FAILED although every
test passed ("Executed N tests, with 0 failures"). The patch reads an absent list as empty. Without it, no Bazel-run
iOS test can use `XCTExpectFailure` (the composer harness's `HarnessLegacyCrossBlockEditUndoTests` do).

## `rules-apple-unsigned-device-bundles.patch`

`Make.py build --disableProvisioningProfiles` is an explicit unsigned-artifact mode. It removes the profile attributes
from the iOS bundles, but rules_apple 5.0.1's provisioning-profile partial unconditionally failed for device bundles
when an attribute was absent, before the unsigned IPA could be produced. Make.py temporarily applies this patch only
for that explicit mode, enables the `telegram_unsigned_build` feature, and reverses the patch after Bazel exits.
Signed builds keep rules_apple's missing-profile failure unchanged. The resulting IPA is unsigned and must not be
described as installable; it requires a valid profile and signature.

The patch is pinned to the rules_apple submodule revision in `RulePatches.py`. When bumping that submodule, update the
patch and its revision pin together; the Make.py unit test checks that the patch still applies.
