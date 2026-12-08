# kofsavefixer

Fixes bloated `.flash` saves from **Beetle NeoPop** for the game *The King of Fighters: Battle de Paradise*.

## The problem

Every in-game save appends a new 256-byte page to the `.flash` file instead of overwriting the old one. After 32 saves (8 KB) the file is full and the game can no longer save or load it.

This tool keeps only the most recent page (your current progress) and fixes the file header, returning the save to its original size of 272 bytes.

## How to use

1. Close the emulator.
2. Keep `Repair-FlashSave.bat` and `Repair-FlashSave.ps1` in the **same folder**.
3. **Drag your `.flash` save onto `Repair-FlashSave.bat`.**
4. Wait for the green "Repaired" message and press ENTER.
5. Load the game as usual.

A backup named `<save>.backup_<date>_<time>.flash` is created next to your save before anything is changed. If something looks wrong, delete the repaired save and rename the backup back to the original name.

## Tips

- Run it **before** the save reaches 32 pages (for example every 5 to 10 saves) to avoid the lock-up entirely.
- Run it only with the emulator closed, so it does not overwrite the repaired file.

## Options (command line, optional)

```powershell
.\Repair-FlashSave.ps1 "C:\path\to\save.flash"                  # repair in place (with backup)
.\Repair-FlashSave.ps1 "C:\path\to\save.flash" -SeparateOutput  # write <name>_repaired.flash instead
.\Repair-FlashSave.ps1 "C:\path\to\save.flash" -Page 5          # keep page 5 instead of the last one
```

If the game loads the wrong progress after repair, the script prints a note with the page to try; restore the backup and use `-Page N`.

## Troubleshooting

- **"Running scripts is disabled"**: use the `.bat` file; it bypasses the policy for this run only.
- **"Invalid signature" / "Unexpected format"**: the file is not a Beetle NeoPop flash save of this game; nothing was changed.
- **"Nothing to do"**: the save is already at its original size.
