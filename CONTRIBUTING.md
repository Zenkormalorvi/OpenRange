# Contributing to Open Range

Start with [support](SUPPORT.md) for bug reports and compatibility results.
For a larger change, describe the player experience in a feature request first.
See the [roadmap](ROADMAP.md) and [code of conduct](CODE_OF_CONDUCT.md).

## Develop and test

1. Branch from `main`. Run `love .` with LÖVE 11.5. [HANDOFF.md](HANDOFF.md)
   maps features to files and lists device checks.
2. Keep changes focused. Check keyboard and gamepad prompts at 640×480.
   For save changes, test with a copy of an older profile.
3. Run the relevant checks from the repository root. For a menu change, use

   ```sh
   mkdir -p dist/screens
   lua5.3 tests/headless.lua . dist/screens handheld
   ```

   `texlua` also works. The [handheld workflow](.github/workflows/handheld-check.yml)
   lists the full suite. To verify the packages, run

   ```sh
   sh tools/build.sh
   python3 tools/check_release.py
   ```

4. Open a pull request with the change, checks run and any remaining device
   checks. Include screenshots for visual changes. Merging release inputs into
   `main` publishes a PortMaster build. For a release, update `src/version.lua`
   and [CHANGELOG.md](CHANGELOG.md) together.

## Rights and attribution

Submit only material you have permission to share under the applicable project
license. Contributions use MPL-2.0 for software, CC BY-SA 4.0 for original art
and music, and CC BY 4.0 for documentation and screenshots. See [LICENSE](LICENSE)
and [ASSETS-LICENSE.md](ASSETS-LICENSE.md). Keep existing notices and include
the source, authors, license and changes for any third-party material. When
changing generated assets, include the generator changes needed to rebuild them.
