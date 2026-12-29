# Budgie Screenshot Applet (Wayland)

A panel applet for Budgie 10.10+ that takes screenshots of a monitor, a window or a selection. It's a remake of the classic [budgie-screenshot-applet](https://github.com/cybre/budgie-screenshot-applet) for Budgie's Wayland session.

![Screenshot](docs/popover.png)

## Features

* **Screen**, **Window** (pick from a list) and **Selection** capture
* Dialogs can't be captured on their own in Window mode (labwc draws them as part of their parent window), so picking one switches to Selection
* Delay, show-pointer and save-to-disk options at the top of the popover
* Copies to the clipboard; saving to disk is optional
* Collapsible list of recent screenshots with copy, edit, show-in-folder and delete
* Edit button with a choice of editor: the installed ones are detected (native or Flatpak), or use your own command
* Countdown and a random face on the panel icon, optional screen flash and shutter sound
* Choice of classic or Budgie Screenshot style icons
* Middle-click the panel icon for a quick selection capture
* Translations: German, French, Polish, Spanish

## Requirements

* Budgie 10.10 or newer (Wayland session)
* `grim`, `slurp`, `wl-clipboard`
* Window capture needs grim 1.5+ and a compositor that supports toplevel capture (recent labwc)
* Optional: an image editor (see below), `canberra-gtk-play` for the shutter sound

## Editing

Pick an editor in the applet settings. The dropdown lists whichever of these are installed, either in your `PATH` or as a Flatpak:

Satty, Swappy, Gradia, ksnip, Drawing, Pinta, Krita, GIMP

Satty and Swappy save over the screenshot, so the applet's copy/save keep working with your annotations. Flatpak editors get the file through Flatpak's file forwarding.

Choose **Custom command** to run anything else. These placeholders are replaced in the command:

| Placeholder | Becomes |
|---|---|
| `%f` | the file path |
| `%u` | the file URI (`file:///...`) |
| `%d` | the folder the file is in |
| `%n` | the file name |
| `%%` | a literal `%` |

Without `%f` or `%u` the path is added at the end, so `gradia` alone works. Examples: `gradia %f`, `flatpak run --file-forwarding be.alexandervanhee.gradia @@ %f @@`, `myeditor --input=%f --title=%n`.

## Code layout

* `src/core/` — no widgets: capture pipeline, history, editor presets, notifications, file and process helpers
* `src/ui/` — the panel icon, popover pages, settings view and shared widget helpers
* `helper/` — the small Wayland program that lists windows for Window capture

## Install (Solus)

Download the `.eopkg` from the [latest release](https://github.com/kubasama/budgie-screenshot-applet-wl/releases/latest) and install it:

```sh
sudo eopkg it budgie-screenshot-applet-wl-*.eopkg
```

Log out and back in, then add **Screenshot** in *Budgie Desktop Settings → Panel → +*.

Updates aren't automatic: check the Releases page for new versions.

## Building from source

Build dependencies: `meson`, `vala`, and the development files for `budgie-3.0`, `libpeas-2`, `gtk+-3.0`, `gtk-layer-shell-0` and `wayland-client`.

```sh
meson setup build --prefix=/usr
ninja -C build
sudo ninja -C build install
```

To build an `.eopkg` instead:

```sh
sudo eopkg it solbuild && sudo solbuild init    # one time
./packaging/make-eopkg.sh
```

## License

GPL-2.0-or-later. See [LICENSE](LICENSE).

Credits:
* Classic mode icons and the panel face idea: [budgie-screenshot-applet](https://github.com/cybre/budgie-screenshot-applet) by Stefan Ric
* Budgie-style mode icons: [Budgie Desktop](https://github.com/BuddiesOfBudgie/budgie-desktop)'s screenshot tool
* `ext-foreign-toplevel-list-v1.xml`: wayland-protocols (MIT)
