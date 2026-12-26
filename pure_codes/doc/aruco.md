# ArUco markers and AprilTags

`encodeAruco` and `ArucoDecoder` generate and read ArUco markers and AprilTags, which have the same structure. Programs for augmented reality, robots and cameras use them.
A marker has only a number. The program uses the number and the four corners, for example to calculate where to draw an object.

| `ArucoFormat` | Dictionary of OpenCV | Numbers | Cells that the decoder repairs |
|---|---|---|---:|
| `aruco4x4` | `DICT_4X4` | 0 to 49 | 0 |
| `aruco5x5` | `DICT_5X5` | 0 to 49 | 2 |
| `aruco6x6` | `DICT_6X6` | 0 to 49 | 4 |
| `aprilTag36h11` | `DICT_APRILTAG_36h11` | 0 to 586 | 3 |
| `aprilTag25h9` | `DICT_APRILTAG_25h9` | 0 to 34 | 2 |
| `aprilTag16h5` | `DICT_APRILTAG_16h5` | 0 to 29 | 0 |

- **Which one to use:** `aruco6x6` has the fewest wrong reads. `aruco4x4` has the largest cells for the same paper, but it is so
  simple that other dark shapes can look like it.
- **AprilTag:** `aprilTag36h11` is the usual family for robots. `aprilTag16h5` is as simple as `aruco4x4`.
- **Formats:** give the decoder only the kinds that you use, for example `formats: {.aruco6x6}`.
- **Border:** the paper around a marker must be light, with a width of one cell or more.

## Limits

- Each ArUco dictionary has only its first 50 markers. The dictionaries of OpenCV have up to 1000.
- The decoder gives the corners, and not the position of the camera. For that, the program also needs the size of the marker
  and the properties of the camera.
- It does not read the other families of AprilTag, such as `tagStandard41h12`, or ARToolKit, or markers that are light on a dark background or mirrored.
- The full border must be visible. If an object covers a part of it, the decoder does not find the marker.

## Results

- **Tables:** the smallest distances between two markers are 4, 8 and 13 cells. These agree with the number of cells that OpenCV
  can repair in each dictionary: 1, 3 and 6.
- **AprilTag tables:** all 652 tags come from the source of AprilTag 3. The smallest distances are 11, 9 and 5 cells, as in the
  names of the families.
- **False reads:** 1 in 536 real photos with QR codes. It is an `aruco4x4`. There was no false AprilTag.
- **Wrong numbers:** 0 in all the simulated photos.

No test uses a photo of a printed marker. The table has the part of simulated photos that the decoder reads, with 12 photos for
each value. The paper has a side of 240 pixels, if the table does not give a different size.

| Condition | 4x4 | 5x5 | 6x6 | April 36h11 | April 25h9 | April 16h5 |
|---|---:|---:|---:|---:|---:|---:|
| Side of 55 pixels | 100% | 100% | 100% | 100% | 100% | 100% |
| Blur with a sigma of 6 pixels | 100% | 100% | 100% | 100% | 100% | 100% |
| Noise with a sigma of 110 | 100% | 100% | 100% | 100% | 100% | 100% |
| Tilt of 72° | 100% | 100% | 100% | 100% | 100% | 100% |
| Bend of 60° | 100% | 58% | 42% | 42% | 92% | 100% |
| Bend of 90° | 67% | 25% | 17% | 25% | 42% | 42% |
| White sticker with 20% of the side | 42% | 92% | 100% | 92% | 92% | 33% |
| White sticker with 30% of the side | 8% | 67% | 92% | 75% | 67% | 8% |
| White sticker with 40% of the side | 0% | 25% | 58% | 33% | 25% | 0% |
| 5 scratches | 83% | 92% | 92% | 92% | 83% | 58% |
| Dirt on 12% of the area | 83% | 83% | 67% | 67% | 83% | 42% |
| **All 684 photos** | **486** | **520** | **544** | **523** | **528** | **462** |

A decode of these photos needs 2 to 60 ms for most conditions, and up to 160 ms with much noise.

To measure this on your computer, run `task benchmark:matrix -- --codes=aruco4x4,aruco5x5,aruco6x6 --photos=12`.
