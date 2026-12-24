# Secure Boot Is Not Enabled? Check Your PC for Games in 30 Seconds

Battlefield 6, Call of Duty: Black Ops 7, Valorant (VAN9001, VAN9003) and other games with anti-cheat now ask for **Secure Boot** and **TPM 2.0**.

Many players turn Secure Boot on in the BIOS, and the game still says it is off. This free tool checks your PC and tells you, in plain English, **which setting is the real problem and what to change**.

It works on Windows 11 and Windows 10.

## What it checks

| Check | What you want to see | Why it matters |
| --- | --- | --- |
| Boot mode | UEFI | Secure Boot cannot run in old Legacy (CSM) mode |
| System disk | GPT | UEFI needs a GPT disk. An MBR disk keeps you stuck in Legacy mode |
| Secure Boot | On | What the game asks for |
| TPM | Found, version 2.0 | The game's anti-cheat and Windows 11 use it |
| Windows | Windows 10 22H2 or Windows 11 | Some games need a recent Windows version |
| Memory integrity | Shown for information | Some anti-cheats look at it |
| 2023 Secure Boot certificate | Installed (run as administrator) | The 2011 certificates expired in 2026 |

## The most common reasons a game says Secure Boot is off

| What the tool finds | What it means | What to do |
| --- | --- | --- |
| Boot mode: Legacy | Windows was installed in old Legacy (CSM) mode | Convert the disk to GPT first, then switch the BIOS to UEFI and turn Secure Boot on. The tool shows the exact steps |
| Boot mode: UEFI, Secure Boot: Off | Your PC is ready. Secure Boot is just turned off | Turn it on in the BIOS. If the BIOS already says Enabled, choose "Restore Factory Keys" in the Secure Boot menu |
| TPM: Not found | The TPM is built in, but turned off | Turn on Intel PTT, AMD fTPM or "Security Device Support" in the BIOS |
| TPM: version 1.2 | The PC has an older TPM | Look for a TPM 2.0 option or a BIOS update |

## Safe by design

- **Read-only.** It changes nothing. It only tells you what to change yourself.
- **No administrator rights needed.** Run it as administrator to see a little more.
- **Offline.** It sends nothing anywhere.
- **No tricks.** It does not bypass anti-cheat or fake Secure Boot. It helps you turn the real settings on.

## How to run it

1. Download [`Check-SecureBoot.ps1`](https://github.com/30SecondPCTips/secure-boot-check/releases/latest/download/Check-SecureBoot.ps1). One click: the file goes to your Downloads folder.
2. Open the Start menu, type **PowerShell** and open **Windows PowerShell**.
3. Paste this line and press Enter:

   ```powershell
   powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Downloads\Check-SecureBoot.ps1"
   ```

   `-ExecutionPolicy Bypass` only applies to this one run. It does not change your PC's settings.

## Example: Secure Boot "enabled" in the BIOS, but the game says no

```text
Secure Boot and TPM check
-------------------------
Windows             : Windows 11 25H2
Boot mode           : UEFI
System disk         : GPT
Secure Boot         : Off
TPM                 : Found (version 2.0)
Memory integrity    : Off
2023 certificate    : Run as administrator to check

Result
Your PC uses UEFI, so it is ready for Secure Boot. It is just turned off.

What to do
1. Restart into the BIOS (usually Del, F2 or F10 while the PC starts).
2. Make sure CSM is off, then set Secure Boot to Enabled.
3. If the BIOS already says Enabled, look for "Restore Factory Keys" or "Install default
   Secure Boot keys" in the Secure Boot menu, choose it, then save and restart.
4. Run this tool again. Secure Boot should now say On.
```

## Before you change the BIOS

- **Legacy mode? Convert the disk first.** If you turn CSM off while the disk is still MBR, Windows will not start. Microsoft's MBR2GPT tool converts the disk without deleting your files, but back up first and turn off BitLocker.
- **BIOS names differ.** Secure Boot is often under Boot or Security. TPM is often called Intel PTT, AMD fTPM or Security Device Support.
- **Laptops from a PC maker** (Dell, HP, Lenovo, ASUS, Acer, MSI) have their own guides. Search your model name plus "enable Secure Boot".

## Questions

**Will this turn Secure Boot on for me?**
No. Secure Boot and TPM are BIOS settings, so only you can change them. The tool tells you exactly which one and how.

**Is it safe to turn on Secure Boot?**
Yes, on a PC that uses UEFI and a GPT disk. The tool checks both first.

**Does it work on Windows 10?**
Yes. Some games now need Windows 11, so check the game's own requirements too.

**I reinstalled Windows, and now it isn't activated. Can you help with that too?**
Yes: [windows-not-activated](https://github.com/30SecondPCTips/windows-not-activated) finds out why and what fixes it.

## Use it in your own scripts

```powershell
$info = & .\Check-SecureBoot.ps1 -AsObject
$info.Result      # Ready, or Needs a change
$info.WhatToDo    # the steps, as a list
```

## Learn more

- Windows not activated after a new motherboard or reinstall? [windows-not-activated](https://github.com/30SecondPCTips/windows-not-activated)
- Check your Windows license type: [windows-license-check](https://github.com/30SecondPCTips/windows-license-check)
- Building a PC? [How to get Windows 11 on a new PC build](https://kbkeys.com/windows-11-new-pc-build/)
- More short tips: [30 Second PC Tips on YouTube](https://www.youtube.com/@30SecondPCTips)

30 Second PC Tips is made by [KBKeys](https://kbkeys.com), an online store that sells Windows and Office keys.

## License

[MIT](LICENSE). Use it, change it and share it freely.

Microsoft and Windows are trademarks of Microsoft. Game names belong to their owners. This project is not affiliated with or endorsed by Microsoft or any game publisher.
