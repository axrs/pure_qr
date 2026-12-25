# Ring Code: design log

Ideas, decisions and failures, in the order in which they came up. The result is described in
[ring_code.md](ring_code.md). Numbers in this log come from runs on one machine during the work, at that point in time.

## What is weak in a QR code

1. **Three single points of failure.** The three finder patterns are small. Cover one, and most readers find nothing,
   whatever the error correction level is: the level protects the data, not the finder patterns.
2. **Quiet zone.** The standard asks for 4 light modules on each side. Version 1 has 21×21 modules, but needs 29×29.
   Almost half of the paper is empty.
3. **Error correction is blind.** Reed-Solomon needs two words to repair an error, but only one if it knows where the
   damage is. A sticker on a QR code is easy to see for a person, but the format does nothing to make it easy to detect.
4. **8 bits for each character** of a URL or a text with lowercase letters.
5. **Wasted space.** If the text does not fill the version, the rest is padding.
6. **Alignment patterns** cost modules, and give a position only every 16 to 28 modules.

## Ideas considered

| Idea | Decision |
|---|---|
| Colors (as in JAB Code), 2-3 bits for each module | Rejected. It needs a color printer and good light, and it fades |
| LDPC or polar codes with soft decisions | Rejected. Better for random noise, but Reed-Solomon with erasures is better for stains and stickers, and it gives a guaranteed limit |
| Reed-Solomon over GF(4096), one block for each code | Rejected for now. A burst could never overload one block, but it is slower, and GF(256) with blocks of 255 words is close |
| Finder pattern in the center (as in Aztec) | Rejected. It is still one point of failure, and it is poor at giving the perspective |
| Two closed rings around the code, one dark and one light | **Chosen.** See below |
| A 2-bit choice of the mask | Rejected. One fixed scrambler gives a random look, and there are no finder patterns to imitate |

## Principles of the first design

- **The rings are the finder pattern, and also the quiet zone.** On light paper the dark ring stands out; on dark paper
  the light ring does. Their long sides give four precise lines, thus four corners, also if a corner is missing.
- **The header is on all four sides**, 16 modules each. It gives the rotation, a mirror image and the error correction
  level. It is compared with all the possible headers, not decoded, so a lost side is not a problem.
- **A blank area is damage.** The scrambler makes a one-color area of 4×4 modules very improbable. If there is one, it
  is a sticker, a hole or a reflection, and its words are erasures. Each costs one word of error correction, not two.
- **The data is the alignment pattern.** A grid that is in the wrong position reads gray values between modules. The
  decoder can thus move the grid until the modules are clear, with no alignment patterns.
- **No padding.** Free space becomes more error correction.
- **A compression model that already knows URLs and common words.** The two sides start with the same text in memory.

## Log

- **Headers.** The first plan was one lucky seed for all the headers. A search of some minutes gave a distance of only
  12 to 14 modules of 64. *Better:* build the headers of each size one after the other, and skip a header that is too
  near to one before it, in any of the 8 orientations. This guarantees 24 modules, and takes 17 ms for all 81 sizes.
- **Compression.** 14 short texts (URLs, Wi-Fi, vCard, German, French, Japanese) have 710 bytes. First version: 478
  bytes. The learning rate that `lpaq` uses is too high for short texts: a rate of 2 and not 14, and some words of six
  languages in the primer, gave 387 bytes.
- **Missed at first:** text in capitals (`HELLO WORLD 123`) needed 15 bytes, but a QR code needs 11. The payload now has
  the two compact modes of QR also, and takes the smallest result. Thus it is never much worse than QR.
- **First full test.** The reader found each clean code, also on black paper with no border. For the same text and level
  (87 characters, medium), a QR code with its quiet zone needs 49×49 modules, and a Ring Code with a border of 1 needs
  34×34. On the same paper, each module of the Ring Code is thus 1.4 times larger.
- **Failure: 0.1 s for each image, and up to 10 s for an image that it cannot read.** Three causes: the reader made the
  full layout of all 81 sizes only to know where the header is; it moved the grid (slow) also for random matches; and it
  examined sizes with modules smaller than a pixel. A correct header has a score of 0.8 to 1.0, and a random one goes up
  to 0.56. *Fix:* move the grid only if the score is 0.6 or more, and skip the impossible sizes.
- **First comparison, 342 photos: QR 218, Ring 262.** Better with small codes, blur, stickers and dirt. *Worse than QR
  with bent paper* (30°: 83% and 100%) *and with 2 scratches* (67% and 100%). Reasons:
  - *Bend:* a random match with straight sides stopped the search with bent sides.
  - *Scratches:* a line across the code divides the ring in 2 pieces, 2 lines in 3 or 4. The reader tried only pairs.
    This is a real weakness of a ring, which three separate finder patterns do not have. *Fix:* join up to 4 pieces that
    are next to each other and together fill a square.
  - *Slow with failures (1 s):* the position of each module came from the curves again for each step of the grid. *Fix:*
    calculate the positions one time, and use straight lines near them.
- **Idea: the rings train an equalizer.** The colors of the light ring and the header are known. From them, the reader can
  calculate how much light a module gets from its neighbors, and remove it. A QR code reader can do this only with its
  fixed patterns, which are at three places.
- **The equalizer works:** blur with a sigma of 5 pixels (0.7 modules) went from 0% to 100%.
- **Failure: to join the pieces of a cut ring.** With 2 or 3 scratches, some pieces are thin splinters, which the search
  for regions ignores. The number of groups also made it slow. *Removed.* *Better:* make the dark (or light) areas 2
  pixels larger before the search. This closes each narrow cut, and the outline of the code is still the same.
- **Failure: bent sides with corners from straight lines.** On bent paper, two straight lines cross at a wrong position,
  and the curves then start at a wrong position. *Better:* the corners are the positions where the curves cross.
- **The binarizer of the QR decoder makes noise from blank paper.** It does not touch the ring, but gives 30 useless
  regions in an image. A region whose sides are not smooth is now skipped before the search for a header.
- **To close the gaps works:** 5 scratches went from 0% to 100% (QR: 17%).
- **Bend, second reason.** The corners and curves are now exact, but the header still does not agree. If the camera sees a
  bent label at an angle, the middle of a side moves along the side, by up to 2 modules. The corners and the curves do not
  show this. *Fix:* try some movements along the bent sides. The header shows which one is correct, because it is in
  the middle of each side. Then the net of the grid corrects the remaining 0.3 modules.
- **To move the middle of the bent sides works:** a bend of 60° went from 17% to 100% (QR: 33%). From 90°, neither code
  can be read.
- **Check of the claim with a text that nothing can compress:** Ring 278, QR 221 of 342 photos. With a URL: 427 and 326
  of 513. The gain comes from the rings and the erasures, not only from the compression.
- **No false reads** in 126 photos of the BoofCV set, which have QR codes and no Ring Codes.
- **Failure: 3 s for a photo with no Ring Code, up to 15 s.** The search for bent sides examined each random shape.
- **Failure: the ring check was not the slow part.** A stronger check of the rings changed nothing. A measurement of each
  step then showed the reason: the arithmetic of the curves. Two fixes (keep the sides, and use a loop) made it two
  times faster. *Lesson: measure first.*
- **Failure: only the 8 clearest sizes for bent sides.** This was fast, but a bend of 60° went from 100% to 33%. With 14
  sizes it was 89%, and with 20 it was 100%. The limit is now 20. A photo with no code needs 1.1 s, and needed 3 s.
- **JavaScript** gives the same modules and the same compressed bytes as the Dart VM, and passes the tests of the reader.
- **Last comparison, 1026 photos for each text.** URL: QR 662, Ring 851. Text that nothing can compress: QR 667, Ring
  832. No wrong text. An earlier run with 9 photos for each level showed no level where QR was better. With 18 photos there
  is one: a bend of 30° (QR 100%, Ring 94%). With the random text, QR is better for all the bends together (32% and 28%).

## Open ideas

1. **Bent paper.** The search uses one drift for the two bent sides. A model of a cylinder with its real angle can replace
   the drift, the curves and most of the net.
2. **A bend and other damage together.** The reader closes gaps, but does not search for drift with less clear rings.
3. **Rings with two breaks and more damage.** Three finder patterns fail one by one; a ring fails if most of one side is
   not visible. A second way to find a code, from its header or from the texture of its modules, can help.
4. **Reed-Solomon over GF(4096)** for large codes, so that a stain can never damage one block more than another.
5. **Speed for easy codes.** 10 to 25 ms is sufficient for a camera, but the QR decoder needs 0.5 to 10 ms for the same
   photos. It has had much more work on its speed.
6. **Real photos.** All the results are from simulated photos. Print codes and use a real camera before you trust them.
