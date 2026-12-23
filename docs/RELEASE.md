# Making a release

A release is one zip with the folder `@aic` in it, to be unpacked into the Arma 3 folder. It holds `addons/aic_main.pbo` with its signature, the key for servers in `keys`, `mod.cpp`, the README and the
extension `aic_jev` for Windows and Linux with the licences of the packages in it.

**Not tried yet** (2026-12-23): nobody has loaded such a zip in the game or joined a server that has its key. What is
checked is what is in the zip and that the signature fits. Step 3 below is that test.

## Steps

1. Raise the version in `.hemtt/project.toml`, `fn_preInit.sqf` and `extension/aic_jev/Cargo.toml` (the linter
   compares them). `Cargo.toml` is part of the extension's sources, so it needs new binaries in `dist/` too, as
   [its README](../extension/aic_jev/README.md) describes. Merge that.
2. Build it once, in one of two ways:
   - on GitHub: Actions, `release-build`, "Run workflow" on the default branch. The zip is the artifact `aic-release`
     of that run (GitHub packs it into a zip of its own: unpack that first).
   - here: `hemtt release`, then `python tests/check-release.py`. The zip is `releases/aic-<version>.zip`.
3. Unpack it into the Arma 3 folder, start the game with `-mod=@aic`, place the module in Eden, look for `[AIC]` lines
   in the RPT. On a server with `verifySignatures = 2` and the key in its `keys` folder a player with the mod must get in.
4. Tag that commit (`v1.0.0`) and attach **that same zip** to a GitHub release.

## The key

HEMTT makes a new pair of keys for every `hemtt release`, signs with the private one and forgets it. So no private key
exists that could get into the repository, and nobody can sign a changed PBO with our key later. The price: two builds of
the same version have different keys with the same name (`aic_1.0.0`), and a server that has the key of one turns the
players with the other away. So build each version once, hand out exactly that zip, and raise the version for the next.

`.gitignore` keeps `*.hemttprivatekey` and `*.biprivatekey` out in case somebody makes a lasting key.

## Missing before the first public release

Each of these is for the owner to decide:

- **A licence.** The repository has none, and without one nobody may pass the mod on or change it. HEMTT puts a file
  `LICENSE` in the root into the zip (`hemtt license` writes one). The licences of other people's code in the extension
  are there already.
- **The extension in the zip, or not.** It is in there now, because a server needs it for the Jev advice. It does nothing
  without an API key. Without it the zip has 2.8 MB instead of 5.1: delete `.hemtt/hooks/pre_release/extension.rhai` and its three
  names in `tests/check-release.py`.
- **A name and a picture.** The author is "AIC". `logo_ca.paa` and `logo_co.paa` in the root would go along by themselves
  and need `picture` / `logo` lines in `mod.cpp`; until then the launcher shows no picture.
- **What is new.** There is no list of changes for players.
- **The Steam Workshop**, if wanted: `hemtt publish` needs the owner's Steam account, a preview picture and a
  description, and writes `meta.cpp` with the item's number, which belongs into the repository.
