# DexMac

A Mac app for running Samsung DeX on your Mac through [scrcpy](https://github.com/Genymobile/scrcpy), with no external monitor or HDMI cable. Pick the resolution and DPI, click **Launch DeX**, and the DeX desktop opens in a window.

**[Download DexMac 1.0](https://github.com/linggameidianza/DexMac/releases/latest)** · Made by ichio.

<p align="center">
  <img src="docs/dexmac-infographic.svg" alt="DexMac infographic: what the app does, how DPI changes the DeX workspace, how to set it up, and what you need" width="540">
</p>

## Features

- **Choose the desktop size.** Pick from 10 resolution presets, from HD to 4K and ultrawide, or type your own.
- **Adjust the density.** A live preview shows how the DPI changes the space you have to work in.
- **USB or Wi-Fi.** Connect over USB once, enable Wi-Fi debugging, then unplug the cable.
- **Live phone status.** See whether USB and Wi-Fi debugging are working, and what to do if they aren't.
- **Video settings.** Choose H.264, H.265 or AV1, and set the bit rate, frame rate and buffer. **Use Wi-Fi Settings** applies a set of values for wireless use.
- **Everyday options.** Play phone audio on your Mac, keep the phone awake, turn its screen off, or open DeX in full screen.
- **Auto Blocker reminder.** DexMac can remind you to turn Samsung's Auto Blocker back on when you stop DeX.
- **Advanced control.** Add your own scrcpy arguments, copy the full command, and read the output in the console.

## Requirements

- **Mac:** Apple silicon (M1 or later) running macOS 27 or later. Intel Macs aren't supported.
- **Phone:** a Samsung Galaxy phone with One UI 8 (Android 16) or later.
- **Tools:** scrcpy and adb, installed with [Homebrew](https://brew.sh):

  ```sh
  brew install scrcpy
  brew install --cask android-platform-tools
  ```

## Using DexMac

1. Install scrcpy and adb with the commands above.
2. Download **DexMac.dmg** from the [latest release](https://github.com/linggameidianza/DexMac/releases/latest), open it, and drag DexMac to Applications.
3. Open DexMac. The first time, follow [the steps below](#opening-dexmac-for-the-first-time).
4. [Set up your phone](#setting-up-your-phone), connect it with a USB cable that carries data, and tap **Allow** on the phone.
5. Pick a resolution and density, then click **Launch DeX** (⌘↩). Click **Stop** (⌘.) when you're done.

To go wireless, put both devices on the same Wi-Fi network. With the cable connected, click **Enable Wi-Fi Debugging**, then unplug it and click **Connect**. You need to do this again whenever the phone restarts.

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

## Building from source

Open `DexMac.xcodeproj` in a version of Xcode that includes the macOS 27 SDK, then build and run the **DexMac** scheme.

## Credits

DexMac runs on [scrcpy](https://github.com/Genymobile/scrcpy) by Genymobile. It isn't affiliated with Samsung or Genymobile. Samsung DeX, Galaxy and One UI are trademarks of Samsung.
