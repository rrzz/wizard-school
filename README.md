# Wizard School

Wizard School v0.0.10 r2z2 for Visual Pinball X 10.9, Sound Edition.

This repository starts with a recovered source snapshot of the **December 19, 2026 DMD Update**. The complete exported VBScript includes the rules, flipper tuning, CinemaGI runtime and FlexDMD scene actors. The original development history and table construction project are outside this snapshot.

## Play or inspect the table

- [Player's guide](docs/PLAYERS_GUIDE.md) covers the normal ball flow, lessons, scoring and multiball.
- [Table script and display files](table/) include the exact script embedded in the matching VPX, 155 scene GIFs, fonts, display art, INI and NIX.
- [Installation notes](docs/INSTALL.txt) and [change history](docs/CHANGELOG.txt) accompany the release.

To play, use the matching **VPX 10.9 Sound - DMD Update** package. The VPX and DirectB2S binaries are separate from this repository. Extract the package to a new folder and keep the matching filenames. The table already contains this script. To try edits, place the matching VBS beside the VPX in a working folder.

## Release integrity

| File | SHA-256 |
| --- | --- |
| Original VPX | `c641802efc869da3591bdc69a1b19decf1c2d654d7346ebd7bdb4dcfed5e93ef` |
| Extracted VBS | `f63d16354063a6f4d9713ff95066506d282ca78dcd32e6c4fcb2e44f6f0d885b` |

The VBS retains the exact line endings stored in the table. The playable package supplies the geometry, embedded sounds and backglass.

## Later display work

[December 20 presentation sources](motion/) include the award scheduler, transition runtime, Three.js preprocessor and an independently runnable renderer. These are recovered development modules. The December 19 table script above does **not** have the later runtime integrated.

[Watch the earlier Pass 3 replays](https://wizard-school-replays.sprightlysalmon5.chatgpt.site/) to see how the DMD and CinemaGI interact. The fixed caption layout came after those recordings.

The tag [v0.0.10-dmd-source](https://github.com/rrzz/wizard-school/tree/v0.0.10-dmd-source) preserves the release export before the additional motion sources.
