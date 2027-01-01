# Installers

One program for each system that puts the engine, the Ukrainian translation and the HD textures into
the player's own copy of the game. They carry none of it: the newest releases are downloaded from
GitHub and checked against their SHA-256. The same archives lying next to the Windows installer
(or in `--archives DIR` of the Mac one) are used instead of downloading.

- `windows/arcanum-setup.iss`: [Inno Setup](https://jrsoftware.org/isinfo.php) 7.
  `ISCC windows\arcanum-setup.iss`; `/DTest` makes a build that needs no administrator rights.
- `mac/`: Swift, no Xcode project. `build_innoextract.sh WORK_DIR` builds a self-contained
  [innoextract](https://github.com/dscharrer/innoextract) (zlib license) for unpacking the GOG installer,
  then `build.sh WORK_DIR VERSION` makes the app. `test.sh` installs, updates and uninstalls on copies of the game.

What they put into the game folder is listed in `arcanum-setup/` there, next to the files they
replaced; uninstalling puts those back. The names of the release archives are part of the contract:
`arcanum-ce-macos-*.zip`, `arcanum-ce-windows-*.zip`, `arcanum-ua-*.zip`, `arcanum-hd-*.zip`.
