# Assets

Ordner: `models/` (glTF/GLB), `textures/` (PBR-Sätze: albedo, normal, roughness, ao, je Material ein Unterordner),
`audio/` (OGG Vorbis für Musik und Umgebung, WAV für kurze Effekte), `generated/` (im Repo erzeugte Assets,
Skripte dazu in `tools/assets/`).

Regeln (AP 4.1):
- Jede Datei hat eine Zeile in `CREDITS.md` mit Quelle, Urheber und Lizenz. Der Test `test_assets.gd` prüft das.
- Größenbudget: höchstens 8 MB pro Datei und 300 MB für den ganzen Ordner. Texturen in 1K oder 2K, Ton als OGG.
  Statt Git LFS nutzen wir das Budget: LFS-Bandbreite bei GitHub ist knapp, und jeder CI-Lauf und Export
  würde sie verbrauchen.
- Texturen werden als VRAM-komprimiert mit Mipmaps importiert, Normal-Maps als Normal Map.
