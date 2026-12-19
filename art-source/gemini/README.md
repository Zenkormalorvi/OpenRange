# Gemini reference images

These full-size images were produced in Google AI Studio (Gemini) while
the 0.30.0 range art was made. The game does not load them. The textures
it ships are the downscaled sheets in `src/art/`.

They live outside `src/` so `tools/build.sh` leaves them out of the
handheld package. Keep any new source images here too.

`tools/range_art.py` and `tools/landscape.py` still generate the older
0.29 art at the older sizes. Running them overwrites the 0.30.0 sheets
in `src/art/`, so restore those from git if you run them by mistake.
