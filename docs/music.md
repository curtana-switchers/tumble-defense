# Music

Layered music (M10). Code: `Music.songs`, `MusicRules`, `Config.SONGS` / `MAP_MUSIC` / `SONG_LEVELS` / `DJ`.

## Sources
AI-made songs from the user's friend in `assets/ai music/` (git-ignored, 2.2 GB of 32-bit WAVs). Folders: `farm map` Millbrook Farm, `castle` Castle Keep, `catherdral garden` Cathedral Gardens, `jap map` Night Market, `boss` shared boss songs (Castle Keep, Cathedral Gardens), `lobby` the Lobby Mix, `lobby/vip` VIP-only DJ picks, `dragon snake way+` a future map (unused). Tinker's Keep keeps the old library tracks.

## Making the uploads
`scripts/music/plan.tsv` maps each source file to its name. `scripts/music/process.py` (needs ffmpeg, and Demucs in `~/.venvs/demucs`) writes `assets/music/` (git-ignored):
- Map songs are split by Demucs (htdemucs) into **Melody** (other + vocals) and **Beat** (drums + bass), both cut to the song's end with a 1.5 s fade.
- Every song gets one gain to -16 LUFS (a split song's stems share it), a limiter, OGG q5.

```bash
python scripts/music/process.py "assets/ai music" assets/music scripts/music/plan.tsv
```

## Uploading
The user imports `assets/music/` into Studio's Asset Manager; Claude reads the ids through Studio MCP into `Config.SONGS`. A song with any id missing is skipped; a map with none ready keeps the old music. Vip2 and CathedralGardens5 aren't in the game (an upload of each wasn't approved, 0.10.5.1).

## How it plays
- Match: the map variant's ambience always; the map's song with Melody soft in the build phase, Melody and Beat in combat, a boss song whole while a boss lives. A song plays to its end, then a random other one of the list.
- Lobby: the DJ booth's pick, every layer.
