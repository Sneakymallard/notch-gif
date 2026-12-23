# Notch GIF

Animated characters that live in your Mac's Dynamic Island.

![The Notch GIF window](docs/window.png)

- 14 original characters: six anime-style heroes and eight cartoon friends
- Resizes the real Dynamic Island, because it uses a Live Activity and not a window on top
- Seven movements, seven effects, and your own colours, size and speed
- Add your own GIFs and pictures, with optional background removal

## Download for Mac

You need a Mac with a Dynamic Island, Apple silicon, and **macOS 27.3 or later**.

1. Download **Notch-GIF.zip** from the [latest release](https://github.com/Sneakymallard/notch-gif/releases/latest).
2. Open the zip, then drag **Notch GIF** into your **Applications** folder. It won't work from Downloads.
3. Open it. macOS will say it can't check the app, because it isn't notarized by Apple. Click **Done**.
4. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Notch GIF. You only do this once.
5. Pick a character and turn on the switch at the top right.

Only do step 4 if you trust this project. If you'd rather not, build it yourself from the source below.

## Tips

- Closing the window keeps your character in the island. Use the menu bar icon to switch characters or quit.
- Point at the island to see your character larger.
- To add your own character, drop a GIF on the window. Short loops with one clear character work best.
- If macOS ends the island after several hours, click the Notch GIF window to bring it back.
- Animating uses some power. Choose **General → Smoothness → Battery saver** to use less.

## Build it yourself

You need Apple's Command Line Tools (`xcode-select --install`), not the full Xcode.

```bash
git clone https://github.com/Sneakymallard/notch-gif.git
cd notch-gif
./build.sh
```

Then drag `Notch GIF.app` into Applications. An app you built yourself opens without the warning.

Your animations stay on your Mac. The app makes no network connections.
