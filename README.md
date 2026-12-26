# Rodin VoLTE + VoWiFi

A KernelSU/Magisk module that enables VoLTE and Wi-Fi calling on AOSP-based ROMs for the **Poco X7 Pro (rodin)**. It is set up for the Mongolian carriers **ONDO** (428/33) and **Unitel** (428/88).

## Status

- **v6 is untested on a phone.** It passes simulated tests only.
- The method was confirmed on a phone with v4 for ONDO and Unitel.

## Why it is needed

On HyperOS, Xiaomi's `MtkTeleService` gets a carrier list from the cloud and tells the MediaTek radio to allow VoLTE for those carriers. AOSP ROMs don't have that service, so the radio is never told.

After boot, this module:

1. Sends the same message (`MIPC_SET_MDVC_STATE`) to the radio for each listed SIM.
2. Turns on the VoLTE and Wi-Fi calling options in Android's carrier config.
3. Does both again if the SIM, the radio service or the phone app changes, and retries after failures.

## Install

1. Download the zip from [Releases](../../releases).
2. Install it in KernelSU or Magisk, then reboot.
3. Allow about a minute and a half after boot.

The installer refuses to run on other devices.

## Choose carriers

Edit `/data/adb/rodin_volte.conf` and reboot:

```sh
PLMNS="42833 42888"
```

Add codes (MCC+MNC) separated by spaces, or use `PLMNS="all"` for every SIM. Carriers other than ONDO and Unitel are untested.

## Check that it works

```sh
adb logcat -d -s MdvcVolte
```

`applied plmn=...` means the message reached the radio service and Android accepted the settings. It doesn't prove the modem registered for VoLTE, so make a test call as well.

## Calls fail although VoLTE shows as on

On Axion 2.9, VoLTE registered but calls timed out after 32 seconds with modem firmware `MOLY.NR17.R1.MP5.TC8.PR1.SP.V1.P31`. Replacing `modem` and `mcf_ota` together with the P33 pair from Infinity X 3.12 fixed it. Which of the two made the difference is unknown. Firmware images are not included here.

## Limits

- The radio command uses a fixed number (11) in MediaTek's vendor interface. A vendor update could change it.
- After changing to an unlisted SIM, reboot to fully reset the radio's VoLTE state.

## Build and test

```sh
./build.sh          # needs a JDK, zip and the Android SDK
bash tests/run.sh   # simulated, no phone needed
```
