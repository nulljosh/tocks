# The Tocks trailer

31 seconds, wide (1920x1080) and tall (1080x1920), 60 frames a second. One clock runs through the whole film, from 10:10:00 to 10:10:31. The hands stay in the middle of the screen and the face under them changes on the beat: museum pieces, then the real app, then the icon.

```sh
python3 score.py music.m4a      # the music, needs numpy and ffmpeg
node film.mjs                   # tocks-trailer.mp4, needs Chrome and ffmpeg
node film.mjs --tall            # tocks-trailer-tall.mp4, the app in its phone layout
node film.mjs --still 8,24 --out some/folder
```

The app in the film is this repo's own `app.html`, filmed frame by frame on a clock the script controls, so a new version of the app only needs a new run. The music is made in `score.py` from sine waves and noise, nothing borrowed.

## The pictures

All from the Cleveland Museum of Art's Open Access collection, released under CC0. Files in `art/` are named by the museum's artwork id and cropped to the round.

- [Mirror with a Coiling Dragon](https://clevelandart.org/art/1995.367), 700s
- [Plate with Nandi in Center](https://clevelandart.org/art/1989.352), c. 1800
- [Plate with a Portrait of a Gentleman](https://clevelandart.org/art/1966.128), c. 1500–1510
- [Dish with Ginkgo Leaves](https://clevelandart.org/art/2017.61), late 1600s–early 1700s
- [Plate with Arms of the Pucci Family](https://clevelandart.org/art/1942.625), 1532
- [Cover for a Box](https://clevelandart.org/art/2018.290.b), c. 1898–1902
- [Medallion: Coronation of the Virgin](https://clevelandart.org/art/1979.4), late 1400s
- [Dish with a Lion](https://clevelandart.org/art/1966.19), c. 1430–50
- [Plate with Bird and Flower](https://clevelandart.org/art/1969.253), early 1900s
- [The Holy Family with Saint John the Baptist and Saint Margaret](https://clevelandart.org/art/1932.227), c. 1488–93
- [Plate with the Name "Maria"](https://clevelandart.org/art/1944.292), c. 1437
- [Dish with Maple Leaves in Waves](https://clevelandart.org/art/2017.62), late 1600s–early 1700s
- [Plate](https://clevelandart.org/art/2007.188), 1901
- [Footed Plate with Floral Medallion](https://clevelandart.org/art/1989.268), early 700s
- [Large Plate](https://clevelandart.org/art/1966.221), late 1600s
- [Mirror with Concentric Circles and Linked Arcs](https://clevelandart.org/art/1995.306), 100–1 BCE
- [Heraldic Roundel](https://clevelandart.org/art/1948.132), 1500s
- [Dish with Sweet Osmanthus and Cloud](https://clevelandart.org/art/2017.63), late 1600s–early 1700s
- [Mirror with Deities and Kings](https://clevelandart.org/art/1995.331), 100s CE
- [Mirror with Phoenixes, Birds, Butterflies, and Floral Sprays](https://clevelandart.org/art/1973.74), 700s
- [Medal Commemorating the Founding of Saarlouis](https://clevelandart.org/art/1968.32), 1688
