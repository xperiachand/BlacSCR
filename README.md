# BlacSCR 🌑🖥️

**True BlackOut (0 Nits) & Sub-Zero Dimming Menu Bar Utility for iMac & macOS**

**BlacSCR** is a lightweight macOS Menu Bar app built to completely turn off your physical display down to **0 Nits (True BlackOut)** and provide **Sub-zero Dimming**—without putting your Mac to sleep.

---

## 💡 Why I Built This (The iMac Problem)
Unlike MacBooks or external monitors where you can simply turn the brightness all the way down to `0` or power off the monitor, **iMacs do not allow you to completely turn off the built-in display** while the system is running (even at minimum brightness, the backlight stays on).

Based on my own experience working remotely into an **iMac** (via AnyDesk, RustDesk, Parsec, or macOS Screen Sharing), I needed the physical iMac screen in the room to be completely blacked out—just like turning off a monitor—for privacy and power saving, while keeping the remote desktop session 100% active. **BlacSCR** solves this by cutting the hardware backlight to **0 Nits** and zeroing the display Gamma table.

---

## ✨ Key Features
- **🌑 True BlackOut (0 Nits) for iMac & Mac Displays:** Forces the hardware display backlight down to `0.0` (`DisplayServices` & `CoreDisplay`) and zeroes out the display Gamma table (`CGSetDisplayTransferByTable`), making an iMac screen look completely powered off while remaining fully accessible via remote desktop.
- **🌙 Sub-Zero Dimming:** Dim your screen well below macOS's standard minimum brightness threshold using smooth software Gamma attenuation.
- **⏱️ Auto-BlackOut & Auto-Wake Timers:** Schedule your screen to automatically turn off (**Timer BlackOut**) or wake back up (**Timer Nyalakan**, `1–120` minutes with `1m / 5m / 10m / 30m` presets). Starting the Wake Timer while the screen is on immediately engages BlackOut and restores the screen once the countdown finishes.
- **🎛️ Modern Menu Bar Widget:** Clean, Lunar-inspired custom pill sliders for **Hardware Brightness (0–100%)** and **Sub-Zero Dimming (0–100%)**. Runs silently in the Menu Bar with no Dock icon.
- **⌨️ Seamless Keyboard & Media Key Integration:**
  - **`⌘ + ⇧ + B`** (`Cmd + Shift + B`): Global hotkey to instantly toggle **BlackOut (0 Nits)** on or off from anywhere.
  - **`F1` / `F2` (Brightness Down / Up):** Smoothly steps through Hardware Brightness → Sub-Zero Dimming → True BlackOut (0 Nits), and wakes the screen back up simply by pressing `F2`.
- **🛡️ Failsafe Recovery:** Automatically restores hardware brightness and ColorSync gamma settings when quitting the app (including Sub-Zero Dimming) or when display configurations change.

---

## 📦 Installation
1. Go to the [**Releases**](https://github.com/xperiachand/BlacSCR/releases) page and download the latest `.zip` archive.
2. Extract the archive and move **`BlacSCR.app`** to your **`/Applications`** folder.
3. Launch **BlacSCR** — an eye icon (`👁️`) will appear in your macOS Menu Bar.
4. *(Recommended)* Grant **Accessibility / Input Monitoring** permission in **System Settings → Privacy & Security** so global shortcuts (`⌘⇧B`, `F1`/`F2`) work seamlessly across all apps.

> **Note for macOS Gatekeeper:** If macOS shows an *"unidentified developer"* prompt on first launch, right-click `BlacSCR.app` → click **Open**, or run:
> ```bash
> xattr -cr /Applications/BlacSCR.app
> ```

---

## 🛠️ Building from Source
1. Clone this repository:
   ```bash
   git clone https://github.com/xperiachand/BlacSCR.git
   ```
2. Open `BlacSCR.xcodeproj` in **Xcode**.
3. Build and run (`⌘ + R`).

## 🖥️ System Requirements
- **macOS:** macOS 13.0 (Ventura) or later (Apple Silicon & Intel — tested and designed for **iMac** & Mac displays)
