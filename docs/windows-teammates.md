# Friend 360 for teammates with a Windows laptop and an iPhone

## Read this first

**You can't put Friend 360 on your iPhone from a Windows laptop.** iPhone apps that aren't on the App Store can only be installed from a Mac with Xcode. Friend 360 isn't on the App Store.

What you *can* do from Windows: run the **Android version in an Android emulator** (a pretend Android phone on your laptop). You get a **real account**, Nhi can add you as a friend, and you show up in her circle and on the leaderboard for the demo.

The catch: an emulator has **no real health data**, so your steps and sleep will be 0. You can still **log screen time** by hand.

| You want | Do this |
|---|---|
| To be in Nhi's circle for the demo | Follow the steps below (about 30–45 minutes, mostly downloads) |
| Your real iPhone health data in the app | Bring your iPhone to Nhi's Mac. It only works if your iPhone shows **Settings → Privacy & Security → Developer Mode** |

You need:
- The **Friend 360 APK** link Nhi shares: `[APK LINK]`
- Nhi's friend code: **RE63XM**
- About 15 GB of free disk space

---

## Option A: let Claude walk you through it

Open Claude (Claude Code, or claude.ai), paste everything in the box below, then fill in the APK link.

````text
Help me run an Android app on my Windows laptop for a class demo, step by step.
Ask me before installing anything, and wait for me to confirm each step worked.

Context:
- The app is "Friend 360", a Flutter app from my class project. I have its
  Android install file (APK) here: [APK LINK]
- I have a Windows laptop and an iPhone. I know I can't install the iPhone
  version from Windows, so we are using an Android emulator instead.
- I don't need to build the app or install Flutter. Just run the APK.

What I need:
1. Install Android Studio from the official site (developer.android.com/studio).
   Don't use other emulators or sideloading tools (no BlueStacks, AltStore,
   Sideloadly, etc.).
2. Create a virtual device in Android Studio's Device Manager: a Pixel phone
   with a recent Android version (Android 14 / API 34 or newer, "Google Play"
   or "Google APIs" image). Turn on hardware acceleration if Android Studio
   asks (Windows Hypervisor Platform / virtualization in BIOS).
3. Start the emulator and install the APK by dragging the file onto the
   emulator window (or with `adb install` from Android Studio's
   platform-tools if dragging doesn't work).
4. Open Friend 360 in the emulator and help me:
   - Tap "Let's go" and sign up with my email and a password. Don't use
     "Continue with Google": it doesn't work in this build.
   - Pick a name, username and avatar.
   - Open "Invite people" and add the friend code RE63XM.
   - Open "My stats and health sync" and use "Log screen time" to enter
     today's screen time from my iPhone (Settings → Screen Time).
5. If the app says Health Connect has no data, that's expected on an
   emulator. Steps will be 0.

I'll type my own email and password into the app myself.
````

---

## Option B: do it yourself

### 1. Install Android Studio
1. Download it from <https://developer.android.com/studio> and install it with the default options.
2. Open it and let the **Setup Wizard** finish. It downloads the Android SDK and an emulator, which takes a while.
3. If it warns about **hardware acceleration** or **virtualization**, turn on **Windows Hypervisor Platform**: search Windows for *Turn Windows features on or off*, tick it, then restart. If it still complains, turn on virtualization (Intel VT-x / AMD-V) in your laptop's BIOS.

### 2. Make a virtual phone
1. In Android Studio's welcome screen, open **More Actions → Virtual Device Manager**.
2. Click **+ / Create Virtual Device**, pick **Pixel 8** (or any Pixel), then **Next**.
3. Pick a system image with **API 34 or newer** (download it if needed), then **Next → Finish**.
4. Press **▶** next to the device to start it. Wait until you see the Android home screen.

### 3. Install Friend 360
1. Download the APK from `[APK LINK]` to your laptop.
2. **Drag the `.apk` file onto the emulator window.** After a few seconds, Friend 360 appears in the app list. Swipe up on the home screen to see it.

### 4. Sign in and join the circle
1. Open **Friend 360** and tap **Let's go**.
2. Sign up with **your email and a password**. **Don't use "Continue with Google"**: it doesn't work in this build.
3. Pick your name, username and avatar.
4. On the Circle home, tap **Invite people** and add **RE63XM**. Tell Nhi so she can accept.
5. Optional: open **My stats and health sync → Log screen time** and enter today's screen time from your iPhone (**Settings → Screen Time**).

Your steps and sleep will show **0**. That's expected: the emulator has no health data.

---

## Something's wrong?

| Problem | Fix |
|---|---|
| Emulator won't start, or says acceleration is off | Turn on **Windows Hypervisor Platform** and restart (see step 1). Still failing: turn on virtualization in BIOS |
| Dragging the APK does nothing | Wait 10 seconds, then look in the app list. Or ask Claude to install it with `adb install` |
| "App not installed" | The emulator needs Android 8 or newer. Make a new device with API 34+ |
| "Couldn't sign in" with Google | Use **email and password** instead |
| Nhi can't see you | Check you added **RE63XM**, and that Nhi accepted. Pull down on the Circle home to refresh |
