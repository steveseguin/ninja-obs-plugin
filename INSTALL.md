# OBS Plugin for VDO.Ninja - Install / Update / Uninstall

Windows now ships with a GUI installer plus script-based fallback.
Preferred first-run guide: `https://steveseguin.github.io/ninja-obs-plugin/#quick-start`.
Every release archive still includes `QUICKSTART.md` as an offline copy.

For source builds and dependency setup on a fresh machine, see `BUILDING.md`.

Platform quick links:

- Windows: [#windows](#windows)
- Linux: [#install-linux](#install-linux)
- macOS: [#install-macos](#install-macos)

## Package compatibility

| Platform | OBS version | Package to download |
| --- | --- | --- |
| Windows | `32.2.x` or `33.0.x` | `obs-vdoninja-windows-x64-setup.exe` or the matching ZIP |
| Windows | `32.0.x` or `32.1.x` | `obs-vdoninja-windows-x64-obs32.0-32.1-setup.exe` or the matching legacy ZIP |
| Linux (Ubuntu 24.04) | `32.2.x` | `obs-vdoninja-linux-x86_64.tar.gz` |
| Linux (Ubuntu 26.04) | `32.2.x` or `33.0.x` | `obs-vdoninja-linux-x86_64-ubuntu26.04.tar.gz` |
| Linux (Flatpak, x86-64) | Current Flathub OBS, SDK `26.08` | `obs-vdoninja-linux-x86_64.flatpak` |
| macOS (Apple silicon) | `32.2.x` or `33.0.x` | `obs-vdoninja-macos-arm64.pkg` or the matching ZIP |

Do not mix the two Windows builds: OBS 32.2 uses FFmpeg 8, while OBS 32.0-32.1 use FFmpeg 7. This release has no prebuilt package for OBS 31.x or older and makes no compatibility promise for future OBS versions beyond 33.0.x.

## Windows

### Install or update

Recommended (new users):

1. Download `obs-vdoninja-windows-x64-setup.exe` from Releases.
2. Run the installer.
3. On **Select OBS Studio**, confirm the installation you actually use. For a custom or portable build, browse to its root folder or click **Select obs64.exe...** and choose its executable inside `bin\64bit`.
4. Optionally allow peer-to-peer UDP through Windows Firewall on private and/or public networks. The rule applies only to the selected `obs64.exe`; choose the network profiles you use.
5. Review the **OBS Studio folder** on the final confirmation page, then install. Setup checks that the selected folder contains `bin\64bit\obs64.exe` and `bin\64bit\obs.dll` before copying files.
6. On finish, optionally launch the selected OBS and open Quick Start.

Use the existing OBS root (for example, `D:\Custom OBS`), not its `bin`, `bin\64bit`, or `obs-plugins` subfolder. If several OBS copies are installed, select the one you intend to run. Detection is only a suggestion; the folder page also appears on updates.

The primary Windows downloads target OBS `32.2.x` and `33.0.x`. OBS `32.0.x-32.1.x` users must instead download `obs-vdoninja-windows-x64-obs32.0-32.1-setup.exe` or the matching legacy ZIP.

ZIP fallback (`obs-vdoninja-windows-x64.zip`):

1. Extract the ZIP.
2. Open PowerShell or Command Prompt in the extracted folder.
3. Run system-wide install (admin):

```powershell
.\install.cmd
```

The script suggests a detected OBS folder, lets you enter a different folder, and asks for confirmation before copying files. Use `install.cmd` to bypass strict PowerShell script policy for this run only.

Per-user install (no admin):

```powershell
.\install.cmd -CurrentUser
```

Skip post-install quick-start popup:

```powershell
.\install.cmd -NoQuickStartPopup
```

Portable OBS path:

```powershell
.\install.cmd -ObsRoot "D:\OBS\obs-studio"
```

For unattended ZIP installation, specify the target explicitly and add `-Yes -NoQuickStartPopup`:

```powershell
.\install.cmd -ObsRoot "D:\Custom OBS" -Yes -NoQuickStartPopup
```

`-CurrentUser -Yes -NoQuickStartPopup` installs to the current user's shared OBS plugin directory. For a particular custom or portable OBS copy, use `-ObsRoot` instead of `-CurrentUser`.

Unattended setup `.exe` installs can use `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR="D:\Custom OBS"`; the selected folder is still validated.

Firewall changes are opt-in and require administrator access. For ZIP installs, use `-FirewallProfiles Private`, `Public`, or `Private,Public` with `-ObsRoot`; `None` skips them. For unattended setup, select `/TASKS="firewallprivate"` or `/TASKS="firewallprivate,firewallpublic"`. Setup uninstall removes only the plugin-created rule for that OBS path. ZIP users can remove it with `powershell -NoProfile -ExecutionPolicy Bypass -File .\configure-windows-firewall.ps1 -Action Remove -ObsExe "D:\Custom OBS\bin\64bit\obs64.exe"`.

A firewall allow rule can help direct connections but does not guarantee them across every router, VPN, or ISP. A viewer's local `relay` candidate means that viewer allocated TURN; it does not identify which endpoint prevented a direct connection. The fallback signaling server is separate from TURN media relay.

For manual copying, merge **both** `obs-plugins` and `data` from the ZIP into the selected OBS root, including bundled dependencies. Copying only `obs-vdoninja.dll` can leave the plugin without required files. Custom OBS builds still need the matching OBS/FFmpeg package from the compatibility table above.

If you need to run the PowerShell script directly:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

### Uninstall

If installed via setup `.exe`, uninstall via:

- Windows Settings -> Apps -> Installed apps -> `OBS Plugin for VDO.Ninja`, or
- Control Panel -> Programs and Features

For Windows ZIP/script installs, close OBS, then run the command for the copy you installed:

| Where the plugin was installed | Command |
| --- | --- |
| Default `%ProgramFiles%\obs-studio` | `.\uninstall.cmd` |
| Custom or portable OBS root | `.\uninstall.cmd -ObsRoot "D:\OBS\obs-studio"` |
| Current-user copy installed with `-CurrentUser` | `.\uninstall.cmd -CurrentUser` |

For a non-default root, replace the example with the root used at install, even if the installer detected it automatically. The root is the folder containing `bin\64bit\obs64.exe`, not the `obs-plugins` subfolder shown in the install log. A bare `uninstall.cmd` does not detect your previous selection.

The commands above leave plugin data in place. To remove that data too, append `-RemoveData` to the same command, keeping the same root or current-user scope.

<a id="install-linux"></a>

## Linux: OBS Flatpak

Download the Flatpak bundle from the [release assets](https://github.com/steveseguin/ninja-obs-plugin/releases/latest),
or build it with `scripts/build-flatpak.sh`.

Keep your Flatpak OBS installation. Use the separate **`obs-vdoninja-linux-x86_64.flatpak`**
bundle for current Flathub stable OBS on x86-64 Linux (Freedesktop SDK 26.08).
Close OBS, then run in the folder containing the bundle:

```bash
flatpak update com.obsproject.Studio
flatpak install --user ./obs-vdoninja-linux-x86_64.flatpak
flatpak run com.obsproject.Studio
```

Open **Docks → VDO.Ninja Studio**, or add a **VDO.Ninja** source.
Install a newer downloaded bundle with the same command to update the plugin;
it is not yet listed on Flathub. No pacman/native OBS installation is required.

Guide: https://steveseguin.github.io/ninja-obs-plugin/flatpak.html

Build and test instructions: https://github.com/steveseguin/ninja-obs-plugin/tree/main/packaging/flatpak

## Linux (`obs-vdoninja-linux-x86_64.tar.gz`)

New to Linux? See the [illustrated installation and troubleshooting guide](https://steveseguin.github.io/ninja-obs-plugin/linux-installation.html).

Choose the native archive for your Ubuntu version. **Ubuntu 24.04 / OBS 32.2.x**
uses `obs-vdoninja-linux-x86_64.tar.gz`. **Ubuntu 26.04 / OBS 32.2.x or 33.0.x**
uses `obs-vdoninja-linux-x86_64-ubuntu26.04.tar.gz`. The latter uses newer FFmpeg
shared libraries; the two native archives are not interchangeable.
Ubuntu 24.04's stock OBS 30.0.2 package is too old. Check `obs --version` before
installing; see the [OBS Linux installation guide](https://obsproject.com/kb/linux-installation)
for native installation options, and verify the installed version matches this package.
The scripts do not install into Snap or Flatpak. Switching to Flatpak alone does
not make this native archive compatible with its runtime.

The archive includes a private libdatachannel runtime beside the plugin. Keep
the `obs-vdoninja/` directory with `obs-vdoninja.so` when copying files manually.
The installer checks the OBS version and missing shared libraries before copying files.
System installs follow the selected OBS executable's libobs location: `/usr/local`
for official OBS Ubuntu packages or `/usr` for distro packages. Uninstall checks both.

For OBS upgrade handling and the tested version matrix, see
[OBS compatibility and release validation](docs/obs-compatibility-and-release-validation.md).

### Install or update

```bash
chmod +x install.sh
sudo ./install.sh
```

### Uninstall

```bash
chmod +x uninstall.sh
sudo ./uninstall.sh
```

Remove plugin + data:

```bash
sudo ./uninstall.sh --remove-data
```

Use the same install scope when uninstalling: `sudo` for a system install, or
run both scripts without `sudo` for a per-user install. Per-user installs follow
`XDG_CONFIG_HOME` when set, otherwise `~/.config`. Use the same environment when
uninstalling. If you installed in both
scopes, uninstall in both. Updated uninstallers also remove system copies from
Ubuntu's multiarch directory and the older `/usr/lib/obs-plugins` location.

If a load warning remains, open **Help -> Log Files -> View Current Log** and
look for `obs-vdoninja`, `not found`, or an incompatible module version. Include
the OBS version, install type (native/Snap/Flatpak), and log when reporting a problem.
An OBS scene collection can also retain references to a removed VDO.Ninja source.

<a id="install-macos"></a>

## macOS (`obs-vdoninja-macos-arm64.pkg` or `.zip`)

Current Apple silicon packages target OBS 32.2.x and 33.0.x on macOS 13 or later. Bundled
dependencies are checked against that minimum.

`obs-vdoninja-macos-arm64.pkg` is for native Apple Silicon OBS. Intel Macs, and Apple Silicon Macs running Intel OBS under Rosetta, need an `x86_64` or universal package.

### Install or update

Preferred installer:

```bash
sudo installer -pkg obs-vdoninja-macos-arm64.pkg -target /
```

Official release installers are Developer ID signed, notarized, and stapled. The installer repairs user OBS directories left unwritable by older packages. The installer writes diagnostics to `/Library/Logs/obs-vdoninja-installer.log`, including OBS version, architecture, and bundle signature warnings when OBS is detected.

ZIP fallback:

```bash
chmod +x install.sh
./install.sh
```

### Uninstall

Close OBS. From the extracted macOS ZIP, run the uninstaller as the user who runs OBS. It removes the executable from that user’s plugin directory. A `.pkg` installation also stores a copy at `/Library/Application Support/obs-studio/plugins/obs-vdoninja.plugin`. To remove that copy as well, move that specific bundle to the Trash in Finder with administrator access.

```bash
chmod +x uninstall.sh
./uninstall.sh
```

Remove plugin + data:

```bash
./uninstall.sh --remove-data
```

Installer validation details: [docs/macos-installer-validation.md](docs/macos-installer-validation.md)

## Manual install fallback

If scripts are not usable:

**Windows:**
- Copy the plugin binary from `obs-plugins/64bit` into your OBS plugin binary path.
- Copy `data/obs-plugins/obs-vdoninja` into your OBS data path.

**Linux:**
- Copy the plugin binary from `lib/x86_64-linux-gnu/obs-plugins` into your OBS plugin binary path.
- Copy the adjacent `obs-vdoninja/` private runtime directory into that same path.
- Copy `share/obs/obs-plugins/obs-vdoninja` into your OBS data path.

**macOS:**
If the signed package is already installed system-wide, quit OBS and copy the complete signed bundle into the account that runs OBS:

```bash
mkdir -p "$HOME/Library/Application Support/obs-studio/plugins"
ditto "/Library/Application Support/obs-studio/plugins/obs-vdoninja.plugin" \
  "$HOME/Library/Application Support/obs-studio/plugins/obs-vdoninja.plugin"
```

For a fresh installation, open the release `.pkg` in Finder or run the extracted ZIP’s `install.sh`. The ZIP script assembles the bundle with its dependent libraries, localization files and property list, then signs it locally.

## Verify in OBS

After install/update, restart OBS and confirm:

- `Settings -> Stream` includes `VDO.Ninja`
- `Add Source` includes `VDO.Ninja Source`

## Windows troubleshooting

If OBS log shows `obs-vdoninja.dll not loaded` and `Service 'vdoninja_service' not found`:

1. Fully close OBS.
2. Remove old plugin files from `C:\Program Files\obs-studio\obs-plugins\64bit\obs-vdoninja.dll`.
3. Reinstall from the newest setup `.exe` (preferred) or release ZIP with `install.cmd`.
4. Reopen OBS and check the newest log in `%APPDATA%\obs-studio\logs\`.

This plugin should not require replacing OBS core DLLs manually.

If portable OBS shows `Failed to load theme` when launched from a terminal:

1. Launch from the OBS executable directory (`bin\64bit`), not from the portable root.

```powershell
cd "D:\OBS\obs-studio\bin\64bit"
.\obs64.exe --portable
```

Or:

```powershell
Start-Process -FilePath "D:\OBS\obs-studio\bin\64bit\obs64.exe" -WorkingDirectory "D:\OBS\obs-studio\bin\64bit" -ArgumentList "--portable"
```

## Arch Linux / AUR packaging

Arch users should build the source package in
[`packaging/arch`](packaging/arch/README.md), which links to Arch's installed
OBS SDK (32.2 or newer) and media libraries. The resulting Arch package requires the same OBS major and minor version it was built against.
The development recipe is available in this repository and is not yet published
to the public AUR. Use `makepkg -si` to build/install and `pacman -R obs-vdoninja-git`
to remove it. Rebuild after runtime ABI upgrades.
