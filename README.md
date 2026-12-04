# Place

A Rojo place. Scripts live under `src/` and sync into Roblox Studio.

## Where Rojo shows up in Cursor

The Rojo extension (`evaera.vscode-rojo`) does not add a sidebar icon. After this folder is open, look at the **bottom-right status bar** for a rocket button labeled **Rojo**. You can also open the Command Palette and run **Rojo: Open Menu**.

That button appears only when the workspace contains a `*.project.json` file. This repo’s file is `default.project.json`. If the button is missing, reload the window once so the extension host scans the folder.

## Sync with Studio

Rojo 7.7.1 is on the PATH in this environment.

```bash
rojo serve
```

In Roblox Studio, connect with the Rojo plugin. From the Rojo menu in Cursor, choose **Install Roblox Studio plugin** once if Studio does not have it yet.

Build a place file without Studio:

```bash
rojo build -o Place.rbxlx
```

Docs: [rojo.space/docs](https://rojo.space/docs).
