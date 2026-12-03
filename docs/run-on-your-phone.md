# Run Friend 360 on your phone

How to put the app on your own phone, sign in with a real account and share your real health stats with the team.

> Use a real phone. Computers and simulators have no health data, and the **Mac desktop app only has practice accounts** (they never reach your friends).

## Which guide is yours?

| You have | Do this |
|---|---|
| An **Android** phone | [Android](#android) on any computer (Windows, Mac or Linux) |
| An **iPhone** | [iPhone](#iphone). You need a Mac, so the easiest way is to plug into Nhi's Mac |
| An **iPhone** and only a **Windows** laptop | You can't install on the iPhone from Windows. See [Windows laptop + iPhone](windows-teammates.md) |

---

## Android

### 1. One-time setup on your computer

1. Install Flutter: <https://docs.flutter.dev/get-started/install>. Pick your OS and follow the **Android** steps, which include Android Studio.
2. Run `flutter doctor` and fix anything it marks with ✗ under **Flutter** and **Android toolchain**.
3. Get the code, or update it if you already have it:

   ```bash
   git clone https://github.com/nhitran53/life360.git
   cd life360
   git checkout main
   git pull
   flutter pub get
   ```

### 2. Set up your phone

1. **Turn on Developer options:** Settings → About phone → tap **Build number** 7 times.
2. **Turn on USB debugging:** Settings → System → Developer options → **USB debugging**.
3. Plug the phone into your computer. When the phone asks **Allow USB debugging?**, tap **Allow**.
4. On Android 13 or older, install **Health Connect** from the Play Store. Android 14+ has it built in.

### 3. Install the app

```bash
flutter devices
```

Your phone should be in the list. Copy its id (the second column), then:

```bash
flutter run --release -d <your-phone-id>
```

The first build takes a few minutes. After that the app stays on your phone, so you can unplug it.

### 4. Sign in

Use **email and password**: tap **Let's go**, then create your account.

> **Google sign-in won't work for you yet.** Google only trusts builds from computers registered in Firebase (#72). To fix that, run this in the `android` folder and send Nhi the `SHA1` line under `Variant: debug`:
>
> ```bash
> cd android
> ./gradlew signingReport
> ```

---

## iPhone

An iPhone app can only be installed from a Mac with Xcode. You **don't** need a paid Apple Developer account.

### Easiest: use Nhi's Mac

1. On your iPhone, turn on **Settings → Privacy & Security → Developer Mode** (the phone restarts).
2. Plug your iPhone into Nhi's Mac and unlock it. Tap **Trust This Computer** if asked.
3. Nhi runs:

   ```bash
   flutter devices
   flutter run --release -d <your-iphone-id>
   ```

4. The first time, iOS blocks the app. On your iPhone go to **Settings → General → VPN & Device Management**, tap Nhi's Apple ID under **Developer App**, then tap **Trust**.
5. Open **Friend 360**.

> The app stops opening after **7 days** (free Apple accounts work this way). Plug in again to reinstall it; your account and stats stay.

### Using your own Mac

This takes more setup: the app's bundle id (`com.nhitran.life360`) belongs to Nhi's Apple account, and Google sign-in is tied to it. Use Nhi's Mac unless you can't.

---

## First run (everyone)

1. **Sign in.** On iPhone, use **I already have an account → Continue with Google** or email and password. On Android, use email and password (see above). Pick a name, a username and an avatar.
2. **Allow health access.** On **My stats and health sync**, tap **Connect Apple Health** (or **Connect Health Connect** on Android). When the Apple Health or Health Connect screen opens, turn on Steps, Sleep, Workouts and Active calories, then tap **Allow**.
3. **Tap Sync now.** Your numbers should appear on My Stats.
4. **Add the team.** Tap **Invite people** on the Circle home, or open **Account** to see your **friend code**. Add each other by friend code or username, and accept the requests.
5. **Log screen time** on My Stats if you want to compete on it. iPhones don't let apps read it, so type in today's number from Settings → Screen Time.

Your friends see your stats after you **open the app and sync**. If your numbers look old to someone, open the app and pull down to refresh.

## Privacy

You choose what friends see in the **Privacy** tab. Sleep and screen time are private until you turn them on.

## Something's wrong?

| Problem | Fix |
|---|---|
| `flutter devices` doesn't show the phone | Unlock it, re-plug the cable, and accept the trust / USB debugging prompt |
| My Stats shows zeros | Check that health access is on (iPhone: Settings → Health → Data Access & Devices → life360; Android: Health Connect → App permissions), then tap **Sync now** |
| "Untrusted Developer" on iPhone | Settings → General → VPN & Device Management → Trust |
| The iPhone app won't open after a week | The 7-day limit: plug in and reinstall |
| Google sign-in fails on Android | Use email and password, or send Nhi your SHA-1 (see above) |
