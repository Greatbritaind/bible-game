# Map Editor (Britain's browser map painter)

The editor is a private Claude artifact: https://claude.ai/artifact/Ni3yBYUscC5dXAQfD7cBxg
Source: `editor.html` here (published from a folder with `data/` and `img/` next to it).

## Refresh the editor's maps (after any map change, by Claude or a PC save)
    ruby -r time tools/mapeditor/export.rb game OUT_DIR    # writes OUT_DIR/data + OUT_DIR/img
    cp tools/mapeditor/editor.html OUT_DIR/index.html
Then publish OUT_DIR/index.html to the artifact URL above with every file under data/ and img/.

## When Britain says she sent changes
1. ArtifactData list `sends` (and `notes`) on the artifact URL. Sends with status "sent" are new.
2. Save the send to a file (ArtifactData get with out_dir), then
       ruby tools/mapeditor/apply.rb game SEND.json SEND_ID
   Tiles change only where the map still has the value the editor started from; clashes are reported.
   It bumps System magic_number and adds SEND_ID to state.json "applied".
3. Update the send: status "built" (in the work branch) → "published" (live), plus a short `reply`.
4. Add an entry to state.json "changes" for Claude's own map edits: {at, note, maps: [ids], before: <commit before the change>}
   so the editor can show before/after.
5. Re-export and republish the editor.
6. Britain's standing rule: when she says she sent an update, publish the game right away (main ff-merge + push) — no need to wait for "publish".

Notes: `notes/<id>` {map, x, y, text, by: "britain"|"claude", status: "open"|"done", replies: [{by, text, at}]}.
Reply by appending to `replies`; mark finished ones "done".

Play here: the game reads `?editwarp=MAP,X,Y` and puts the player there after the save loads.
