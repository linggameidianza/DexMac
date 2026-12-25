# DexMac

A Mac app for running Samsung DeX on your Mac through [scrcpy](https://github.com/Genymobile/scrcpy), with no external monitor or HDMI cable. Pick the resolution and DPI, click **Launch DeX**, and the DeX desktop opens in a window.

Made by ichio.

## Requirements

- **Mac:** Apple silicon (M1 or later) running macOS 27 or later. Intel Macs aren't supported.
- **Phone:** a Samsung Galaxy phone with One UI 8 (Android 16) or later.
- **Tools:** scrcpy and adb, installed with [Homebrew](https://brew.sh):

  ```sh
  brew install scrcpy
  brew install --cask android-platform-tools
  ```

## Opening DexMac for the first time

DexMac isn't notarized by Apple, so macOS blocks it the first time you open it on a Mac other than the one it was built on. You only need to allow it once:

1. Move **DexMac** to your Applications folder.
2. Double-click DexMac. macOS says it can't verify the app. Click **Done** (don't move it to the Bin).
3. Open **System Settings › Privacy & Security**.
4. Scroll down to **Security**. Next to "DexMac was blocked to protect your Mac", click **Open Anyway**.
5. Enter your Mac password or use Touch ID, then click **Open Anyway** again.

From then on, DexMac opens normally.

> **Note:** On macOS 15 and later, right-clicking the app and choosing **Open** no longer skips this check. Use **Open Anyway** in System Settings.

If the **Open Anyway** button doesn't appear, you can remove the download flag in Terminal instead:

```sh
xattr -dr com.apple.quarantine /Applications/DexMac.app
```

Only do this for copies of DexMac you got directly from someone you trust.

## Setting up your phone

DexMac includes a step-by-step **Phone Setup** guide (the **?** button in the toolbar) covering:

- Turning on USB debugging
- Turning on Wi-Fi debugging
- Checking and turning off Samsung's Auto Blocker, and the risks of doing so
