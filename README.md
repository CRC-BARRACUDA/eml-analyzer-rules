# eml-analyzer-rules

The rules the [EML Analyzer](https://github.com/CRC-BARRACUDA/limen-eml-analyzer) module of Limen scores a message with: what about an email is worth points, written in files, and released on their own so that a new rule needs no new build of the module.

## What is here

| | |
|---|---|
| `rules/VERSION` | The version of this set: numbers with dots between, `1.4.0`. |
| `rules/*.toml` | The rule packs. A rule is a name, a condition in [CEL](https://cel.dev) over the facts of a message, and the points it is worth. |
| `rules/lists/*.txt` | The lists the rules name: extensions, hosts, words. One entry a line, `#` starts a comment. |
| `scripts/sign-rules.sh` | Makes and signs a release. |

How a rule is written — its fields, the facts it can read and the functions it can call — is in the module's README, under **Rules**.

## How a release reaches a user

1. **Update rules** on the module's start screen downloads `rules.zip` and `rules.zip.sig` from the latest release of this repository.
2. Limen checks the signature against the team's keys built into it. Unsigned, signed by another key, or changed after signing: discarded.
3. The release is taken only if its `VERSION` is higher than the rules the module already has, and it then replaces them whole.

So only a **signed release on a tag** counts. A commit on a branch, a tag without a release, or a release without the signature reaches nobody.

## Making a release

1. Change the rules or lists, and raise `rules/VERSION`.
2. Commit, merge to `main`, and tag the commit with the version, without a `v`:
   ```sh
   git tag -s 1.4.0
   git push origin main 1.4.0
   ```
3. Make and sign the archive (the team's key has to be in your keyring):
   ```sh
   scripts/sign-rules.sh
   ```
4. Publish the release of that tag with both files attached, under exactly these names:
   ```sh
   gh release create 1.4.0 --verify-tag --title "Rules 1.4.0" dist/rules.zip dist/rules.zip.sig
   ```

A release cannot be taken back by publishing an older one: the module refuses a version that is not higher than what it has. To withdraw a rule, release a higher version without it.

## Notes for whoever writes rules

- A file in `rules/` named anything but `*.toml`, and in `rules/lists/` anything but `*.txt`, is not read. Names are letters, digits, `_` and `-`.
- A rule that does not parse, or names a list that is not there, does not fire and is listed on the module's dashboard; the others still run.
- A pack may say `schema = N`: the shape of the facts it was written for. A module that does not know that shape yet leaves the pack out and says so.
- Files are kept byte for byte (`.gitattributes`): no line endings are rewritten on the way in or out.
