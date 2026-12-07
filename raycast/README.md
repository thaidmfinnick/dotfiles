# Raycast extensions

Personal Raycast extensions. They are not stowed: run `dot raycast` (Raycast must be open) to
install their npm packages, build them and import them into Raycast. Re-run it after changing one.

| Extension | What it does |
|-----------|--------------|
| `reveal-file` | Search files by name (Spotlight). `↵` opens the folder that holds the file in Finder; `⌘K` lists the other actions: open, open with, Quick Look, copy file/folder path, open the folder in Terminal |

To work on one with live reload: `cd raycast/extensions/<name> && npm run dev`.
After importing, set a hotkey in Raycast Settings → Extensions.
