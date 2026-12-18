Native smoke test on 2026-10-20 using SASpro 1.22.10. Synthetic 64x80 RGB float32 input only. Confirmed native stretch, unchanged source pixels, result creation, and UI construction. Portable unit tests additionally compare Color & Tone output with saved CCDASTRO reference values. No third-party AI commands were executed.

SASpro 2.3.2.post1 on Windows. Native synthetic checks passed for Statistical
Stretch and source preservation, 1:1 comparison, and Blemish Blaster opening
with the separate workflow working copy and selectable Halo Blaster mode.
SRGC refused missing WCS and fetched a public survey reference for a synthetic
512 × 512 Orion field with valid WCS. It returned a finite, same-size correction
with a maximum pixel delta of about 0.0225 and preserved the source. In that
synthetic field, SASpro reported that the survey primarily supplied an exclusion
mask. This verifies integration behavior. Real-image correction quality remains
untested. All 56 unit tests passed.

The v0.6.0 installer passed isolated install, repeated upgrade, uninstall, and
personal-file preservation checks on Windows. The production installer upgraded
the expected SASpro scripts folder. All 15 installed launcher, package, and
preset files matched the build inputs. Native tests then passed again from the
installed package on SASpro 2.3.2.post1.

The v0.6.1 migration passed isolated tests for mismatch, decline, accepted backup,
and backup retention after uninstall. The production test used a copy of the
actual old v0.1.0 installation and verified every backup file byte for byte.
After reloading SASpro 2.3.2.post1, the CCDASTRO menu contained only v0.6.1.
