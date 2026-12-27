# Pure QR

A QR code generator and reader in pure Dart, with **no runtime dependencies** and no native code.

It started as a port of [Paul Miller's qr](https://github.com/paulmillr/qr) (generation and core decoding) and
[Yomu](https://github.com/rebaz94/yomu) (detection), combined into one package.

> [!NOTE]
> **This project is mainly driven by AI.** AI agents wrote most of the code, tests and documentation, under human
> direction and review. Read the code, run the tests, and report anything suspicious.

- [Quick start](#quick-start)
- [Features](#features)
- [Installation](#installation)
- [Generate a code](#generate-a-code)
- [Read a code](#read-a-code)
- [Micro QR and rMQR](#micro-qr-and-rmqr)
- [Errors](#errors)
- [Replace the codec in your tests](#replace-the-codec-in-your-tests)
- [API overview](#api-overview)
- [How it works](#how-it-works)
- [Performance](#performance)
- [Development](#development)

## Quick start

Add the package:

```yaml
dependencies:
  pure_qr: ^2.3.0
```

Then encode a text, draw it in a style, and read it again:

```dart
import 'dart:io';

import 'package:pure_qr/pure_qr.dart';

void main() {
  // Encode a text. Each operation returns a QrResult, and never throws.
  final symbol = encodeQR(text: 'https://github.com/axrs/pure_qr').valueOrNull;
  if (symbol == null) return;

  // Draw the code in a ready-made style, as a PNG file or as SVG text.
  final png = QrPng.render(symbol, style: QrStylePresets.ocean, size: 512).valueOrNull;
  final svg = QrSvg.render(symbol, style: QrStylePresets.ocean).valueOrNull;
  if (png != null) File('code.png').writeAsBytesSync(png);
  if (svg != null) File('code.svg').writeAsStringSync(svg);

  // Read all the codes of an image: raw RGB, RGBA or grayscale pixels, for example a camera frame.
  final image = QrRaster.render(symbol, style: QrStylePresets.ocean, size: 512).valueOrNull;
  if (image == null) return;
  for (final code in QrDecoder.decode(image).valueOrNull ?? const <QrDecodeResult>[]) {
    print('${code.text} at ${code.bounds}');
  }
}
```

Next:

- [Style a code](#style-a-code) shows each shape and each ready-made style.
- [Wi-Fi, contacts and other content](#wi-fi-contacts-and-other-content) makes the text for a Wi-Fi network, a
  contact, an event and more.
- [From a camera](#from-a-camera) reads codes from a Flutter camera in a background isolate.
- [Replace the codec in your tests](#replace-the-codec-in-your-tests) shows how to test your code without real codes.
- [A generator in the browser](#a-generator-in-the-browser) is a web page that makes styled codes with pure_qr.

## Features

- **Generate** QR codes of versions 1–40 with every error correction level. The encoding, version and mask are
  automatic, or you choose them.
- **Style** a code with 16 module shapes, 10 finder shapes, gradients, a logo or a picture, or use one of 15
  ready-made styles. Get it as SVG text, RGBA pixels, a PNG file, or paths for a Flutter `CustomPainter`.
- **Check a style** with `QrStyleCheck`, which finds low contrast and decodes the drawing at several sizes.
- **Make the text** of a Wi-Fi network, an SMS, a call, an email, a WhatsApp chat, a map position, a contact or an
  event with `QrPayload`.
- **Read** one QR code, or all the codes of a photo, from raw RGB, RGBA or grayscale pixels, including rows with padding.
- **Make and read the compact codes** [Micro QR and rMQR](#micro-qr-and-rmqr), for a small or a narrow area.
- **Get the image of a code** that was read: cropped, normalized or as modules.
- **Decode in the background** with `QrWorker`, which skips old camera frames.
- **Decode video** with `QrVideoDecoder`, at up to 60 frames/s for 1080p on a fast computer.

| Platform | Generate and read | `QrWorker` |
|---|:---:|:---:|
| Dart VM and Flutter on mobile and desktop | Yes | Yes |
| Web, compiled to JavaScript or WebAssembly | Yes | No, because the web has no isolates |

**Not supported:** kanji mode, for both generation and reading. The reader skips an ECI designator and reads the bytes as
UTF-8, or as Latin-1 if they are not valid UTF-8.

## Installation

Pure QR needs Dart 3.14.2 or later.

```yaml
dependencies:
  pure_qr: ^2.3.0
```

## Generate a code

`encodeQR` returns a `QrResult<QrSymbol>`. The default is medium error correction. `toBitmap` gives the modules as a
`Bitmap`, with `true` for each dark module and a quiet zone of 2 modules.

```dart
import 'package:pure_qr/pure_qr.dart';

void main() {
  switch (encodeQR(text: 'https://example.com')) {
    case QrSuccess(value: final symbol):
      print(symbol.toBitmap().toASCII());
    case QrFailure(:final reason, :final message):
      print('Cannot encode the text: $reason, $message');
  }
}
```

Use `QrOpts` to control the code, and `get` to draw it in any format:

```dart
import 'package:pure_qr/pure_qr.dart';

void main() {
  final result = encodeQR(
    text: 'HELLO WORLD',
    opts: const QrOpts(
      ecc: ErrorCorrection.high,
      encoding: EncodingType.alphanumeric,
      version: 2,
      mask: 3,
    ),
  );
  final code = result.valueOrNull?.toBitmap(border: 4, scale: 4);
  if (code == null) return;

  for (var y = 0; y < code.height; y++) {
    for (var x = 0; x < code.width; x++) {
      final isDark = code.get(x: x, y: y);
      // Draw the pixel at (x, y).
    }
  }
}
```

| Option | Values | Default |
|---|---|---|
| `ecc` | `low`, `medium`, `quartile`, `high` | `medium` |
| `encoding` | `numeric`, `alphanumeric`, `byte` | The smallest that fits the text |
| `version` | 1–40 | The smallest that fits the text |
| `mask` | 0–7 | The mask with the lowest penalty |

`toBitmap` has a `border`, the width of the quiet zone in modules (2 if you give none), and a `scale`, the pixels for
each module (1 if you give none). The QR standard asks for a border of 4 modules. Use `border: 4` if the area around
the code is not light.

The `QrSymbol` also tells the part of the code that each module belongs to, for a style that draws each part in its
own way: `roleAt` gives a `QrModuleRole` (`finder`, `separator`, `alignment`, `timing`, `format`, `version`, `data`,
`correction`, `remainder` or `quietZone`), `codeWordAt` and `blockAt` give the code word and the block of a data
module, and `blocks` gives the code words of each block. It also has the `version`, `ecc` and `mask` of the code.

| Failure reason | Cause |
|---|---|
| `invalidOptions` | An option is outside its values, or the encoding is `kanji` or `eci` |
| `unsupportedText` | The selected `encoding` cannot hold a character of the text |
| `textTooLong` | The text does not fit in the selected version, or in version 40 |
| `logoTooLarge` | `QrLogo.encode` or `QrStyle.draw`: the code cannot hold the logo |

### Style a code

`QrStyle` draws a code with other shapes and colors. `QrSvg.render` gives SVG text:

```dart
import 'package:pure_qr/pure_qr.dart';

void main() {
  final symbol = encodeQR(text: 'https://example.com', opts: const QrOpts(ecc: .quartile)).valueOrNull;
  if (symbol == null) return;
  const style = QrStyle(
    modules: QrModuleStyle(
      shape: .connected,
      fill: .linear(
        from: (x: 0, y: 0),
        to: (x: 1, y: 1),
        stops: [(offset: 0, color: 0xFF1A73E8), (offset: 1, color: 0xFF7B1FA2)],
      ),
    ),
    finders: QrFinderStyle(ring: .rounded, center: .circle, centerFill: .solid(0xFFE8710A)),
  );
  print(QrSvg.render(symbol, style: style, size: 256).valueOrNull);
}
```

| Option | Values | Default |
|---|---|---|
| `modules.shape` | A `QrModuleShape`. [The module shapes](#module-shapes) shows each one | `square` |
| `modules.size` | The size of each shape, as a part of the module: 0.3–1 | 1 |
| `modules.fill` | `QrFill.solid`, `QrFill.linear`, `QrFill.radial` or `QrFill.cells`. A color is `0xAARRGGBB` | Black |
| `finders.ring`, `finders.center` | A `QrFinderShape`. [The finder shapes](#finder-shapes) shows each one | `square` |
| `finders.ringFill`, `finders.centerFill` | A `QrFill`, or `null` for the fill of the modules (the ring) or of the ring (the center) | `null` |
| `modules.accentFill` | The second color of a shape with two colors, as the dits of `morse`, or `null` for the fill of the modules | `null` |
| `modules.detailFill` | The small details of a shape, as the ribbons of `gifts`. They can be light. `null` for no details | `null` |
| `finders.ringAccentFill`, `finders.centerAccentFill` | The second color of a finder shape with two colors, as the berries of `wreath`, or `null` for the first color | `null` |
| `background` | A `QrFill`, or `null` for no background | White |
| `quietZone` | The light area around the code, in modules | 4 |

Each image below is a code of `https://github.com/axrs/pure_qr`. Run `task images` to draw them again.

#### Module shapes

|  |  |  |  |
|:---:|:---:|:---:|:---:|
| <img src="doc/images/module_square.png" width="111" alt="square"><br>`square` | <img src="doc/images/module_dot.png" width="111" alt="dot"><br>`dot` | <img src="doc/images/module_rounded.png" width="111" alt="rounded"><br>`rounded` | <img src="doc/images/module_diamond.png" width="111" alt="diamond"><br>`diamond` |
| <img src="doc/images/module_connected.png" width="111" alt="connected"><br>`connected` | <img src="doc/images/module_horizontalBars.png" width="111" alt="horizontalBars"><br>`horizontalBars` | <img src="doc/images/module_verticalBars.png" width="111" alt="verticalBars"><br>`verticalBars` | <img src="doc/images/module_crayon.png" width="111" alt="crayon"><br>`crayon` |
| <img src="doc/images/module_circuit.png" width="111" alt="circuit"><br>`circuit` | <img src="doc/images/module_ripple.png" width="111" alt="ripple"><br>`ripple` | <img src="doc/images/module_crossStitch.png" width="111" alt="crossStitch"><br>`crossStitch` | <img src="doc/images/module_octagon.png" width="111" alt="octagon"><br>`octagon` |
| <img src="doc/images/module_pixel.png" width="111" alt="pixel"><br>`pixel` | <img src="doc/images/module_heart.png" width="111" alt="heart"><br>`heart` | <img src="doc/images/module_plus.png" width="111" alt="plus"><br>`plus` | <img src="doc/images/module_confetti.png" width="111" alt="confetti"><br>`confetti` |
| <img src="doc/images/module_morse.png" width="111" alt="morse"><br>`morse` | <img src="doc/images/module_gifts.png" width="111" alt="gifts"><br>`gifts` | <img src="doc/images/module_snowflakes.png" width="111" alt="snowflakes"><br>`snowflakes` | <img src="doc/images/module_candyCanes.png" width="111" alt="candyCanes"><br>`candyCanes` |
| <img src="doc/images/module_lights.png" width="111" alt="lights"><br>`lights` | <img src="doc/images/module_gingerbread.png" width="111" alt="gingerbread"><br>`gingerbread` | <img src="doc/images/module_easterEggs.png" width="111" alt="easterEggs"><br>`easterEggs` | <img src="doc/images/module_bunnies.png" width="111" alt="bunnies"><br>`bunnies` |
| <img src="doc/images/module_chicks.png" width="111" alt="chicks"><br>`chicks` | <img src="doc/images/module_flowers.png" width="111" alt="flowers"><br>`flowers` | <img src="doc/images/module_carrots.png" width="111" alt="carrots"><br>`carrots` | <img src="doc/images/module_pumpkins.png" width="111" alt="pumpkins"><br>`pumpkins` |
| <img src="doc/images/module_ghosts.png" width="111" alt="ghosts"><br>`ghosts` | <img src="doc/images/module_bats.png" width="111" alt="bats"><br>`bats` | <img src="doc/images/module_spiders.png" width="111" alt="spiders"><br>`spiders` | <img src="doc/images/module_candies.png" width="111" alt="candies"><br>`candies` |

Some of these shapes are new:

| Shape | Look |
|---|---|
| `crayon` | Slanted strokes of different widths that go a little out of each module, as a picture that a child colors |
| `circuit` | The traces of a circuit board between dark modules next to each other, with a pad at each end |
| `ripple` | Dots that become larger and smaller in waves from the center of the code |
| `crossStitch` | An X of two threads in each module |
| `octagon` | A square with cut corners |
| `pixel` | 3 × 3 small squares, as the pixels of a screen |
| `heart` | A heart |
| `plus` | A plus sign, as a mark on the drawing of an engineer |
| `confetti` | A rectangle that turns by a different angle in each module |
| `morse` | Morse code: a dah for each 3 dark modules in a line, and a dit for each other one |
| `gifts` | Presents of 2 × 2 or 2 × 1 modules with ribbons, and baubles and stars for the single modules |
| `snowflakes` | Large and small snowflakes, and some snowballs |
| `candyCanes` | Striped candy canes for the vertical lines of dark modules, and peppermints for the single modules |
| `lights` | Light bulbs on a wire |
| `gingerbread` | Cookies with dots of icing, and hearts for the single modules |
| `easterEggs` | Eggs of different sizes with bands |
| `bunnies` | The heads of bunnies. The large ones have a face |
| `chicks` | Chicks with a beak that look to the side |
| `flowers` | Large and small flowers, and tulips with a stem and leaves |
| `carrots` | Carrots with leaves for 1 × 2 modules, and clover for the single modules |
| `pumpkins` | Pumpkins with stems. The large ones have a face |
| `ghosts` | Ghosts with eyes |
| `bats` | Bats and full moons |
| `spiders` | Spiders on threads |
| `candies` | Candies in paper, candy corn and round candies |

#### Finder shapes

The modules of these images are gray, so that the finder patterns are easy to see.

|  |  |  |  |
|:---:|:---:|:---:|:---:|
| <img src="doc/images/finder_square.png" width="111" alt="square"><br>`square` | <img src="doc/images/finder_rounded.png" width="111" alt="rounded"><br>`rounded` | <img src="doc/images/finder_circle.png" width="111" alt="circle"><br>`circle` | <img src="doc/images/finder_leaf.png" width="111" alt="leaf"><br>`leaf` |
| <img src="doc/images/finder_sketch.png" width="111" alt="sketch"><br>`sketch` | <img src="doc/images/finder_octagon.png" width="111" alt="octagon"><br>`octagon` | <img src="doc/images/finder_pixel.png" width="111" alt="pixel"><br>`pixel` | <img src="doc/images/finder_flower.png" width="111" alt="flower"><br>`flower` |
| <img src="doc/images/finder_notched.png" width="111" alt="notched"><br>`notched` | <img src="doc/images/finder_beads.png" width="111" alt="beads"><br>`beads` | <img src="doc/images/finder_telegraph.png" width="111" alt="telegraph"><br>`telegraph` | <img src="doc/images/finder_wreath.png" width="111" alt="wreath"><br>`wreath` |
| <img src="doc/images/finder_snow.png" width="111" alt="snow"><br>`snow` | <img src="doc/images/finder_peppermint.png" width="111" alt="peppermint"><br>`peppermint` | <img src="doc/images/finder_garland.png" width="111" alt="garland"><br>`garland` | <img src="doc/images/finder_cookie.png" width="111" alt="cookie"><br>`cookie` |
| <img src="doc/images/finder_easterEgg.png" width="111" alt="easterEgg"><br>`easterEgg` | <img src="doc/images/finder_paw.png" width="111" alt="paw"><br>`paw` | <img src="doc/images/finder_nest.png" width="111" alt="nest"><br>`nest` | <img src="doc/images/finder_daisy.png" width="111" alt="daisy"><br>`daisy` |
| <img src="doc/images/finder_basket.png" width="111" alt="basket"><br>`basket` | <img src="doc/images/finder_pumpkin.png" width="111" alt="pumpkin"><br>`pumpkin` | <img src="doc/images/finder_mist.png" width="111" alt="mist"><br>`mist` | <img src="doc/images/finder_moon.png" width="111" alt="moon"><br>`moon` |
| <img src="doc/images/finder_web.png" width="111" alt="web"><br>`web` | <img src="doc/images/finder_lollipop.png" width="111" alt="lollipop"><br>`lollipop` |  |  |

| Finder shape | Look |
|---|---|
| `sketch` | A square with edges that are not straight, as if drawn by hand |
| `octagon` | A square with cut corners |
| `pixel` | A small square for each module of the ring, with a narrow gap between them, and one square in the center |
| `flower` | A flower with 8 round petals |
| `notched` | A square with a square notch in each corner |
| `beads` | A bead for each module |
| `telegraph` | A ring of dits and dahs, with the knob of a telegraph key as the center |
| `wreath` | A wreath of leaves with berries and a bow, with a present as the center |
| `snow` | A circle with snowflakes on it, and a large snowflake as the center |
| `peppermint` | A ring of candy with stripes, and a peppermint as the center |
| `garland` | A square wire with light bulbs, and a bauble with a star as the center |
| `cookie` | A cookie with dots, and a cookie with a heart as the center |
| `easterEgg` | A circle with dots, and an egg with bands as the center |
| `paw` | A ring of wool, and the print of a paw as the center |
| `nest` | A nest of twigs, and an egg with a crack as the center |
| `daisy` | A ring with small flowers, and a daisy as the center |
| `basket` | The square rim of a basket, and a square of the same basket as the center |
| `pumpkin` | A ring of vines, and a pumpkin as the center |
| `mist` | A ring of mist, and a ghost as the center |
| `moon` | A ring with craters, and a bat on a full moon as the center |
| `web` | A web, and a circle with a spider as the center |
| `lollipop` | A ring of candy with slanted stripes, and a lollipop as the center |

The look of `crayon`, `confetti` and `sketch` changes from module to module, but the same code always gives the same
drawing. Each of these shapes keeps a dark center in each dark module, and the tests decode each one with 3 pixels for
each module, with and without a blur.

#### Ready-made styles

`QrStylePresets` has 16 ready-made styles, and `QrStylePresets.all` gives each one with its name:

```dart
final svg = QrSvg.render(symbol, style: QrStylePresets.crayon);
```

|  |  |  |  |
|:---:|:---:|:---:|:---:|
| <img src="doc/images/preset_classic.png" width="111" alt="classic"><br>`classic` | <img src="doc/images/preset_soft.png" width="111" alt="soft"><br>`soft` | <img src="doc/images/preset_dots.png" width="111" alt="dots"><br>`dots` | <img src="doc/images/preset_ocean.png" width="111" alt="ocean"><br>`ocean` |
| <img src="doc/images/preset_sunset.png" width="111" alt="sunset"><br>`sunset` | <img src="doc/images/preset_forest.png" width="111" alt="forest"><br>`forest` | <img src="doc/images/preset_crayon.png" width="111" alt="crayon"><br>`crayon` | <img src="doc/images/preset_circuit.png" width="111" alt="circuit"><br>`circuit` |
| <img src="doc/images/preset_ripple.png" width="111" alt="ripple"><br>`ripple` | <img src="doc/images/preset_stitch.png" width="111" alt="stitch"><br>`stitch` | <img src="doc/images/preset_professional.png" width="111" alt="professional"><br>`professional` | <img src="doc/images/preset_dev.png" width="111" alt="dev"><br>`dev` |
| <img src="doc/images/preset_fun.png" width="111" alt="fun"><br>`fun` | <img src="doc/images/preset_blueprint.png" width="111" alt="blueprint"><br>`blueprint` | <img src="doc/images/preset_confetti.png" width="111" alt="confetti"><br>`confetti` | <img src="doc/images/preset_morse.png" width="111" alt="morse"><br>`morse` |

| Style | Look |
|---|---|
| `classic` | Black squares on white, as the QR standard shows |
| `soft` | Round squares that join, in dark slate, with round finder patterns |
| `dots` | Dots, with round finder patterns |
| `ocean` | Blue to violet, with leaf finder patterns |
| `sunset` | Deep red to orange on cream, with diamonds |
| `forest` | Dark green vertical bars, as the stems of plants |
| `crayon` | A picture that a child colors with crayons, with finder patterns drawn by hand |
| `circuit` | The traces of a circuit board, dark green on a pale board |
| `ripple` | Dots in waves from the center, in a radial gradient of dark teal to indigo |
| `stitch` | Red cross-stitch on linen |
| `professional` | Navy squares with cut corners, for a business card or a report |
| `dev` | The pixels of a screen, in the color of text on a code page, with a violet center in each finder pattern |
| `fun` | Hearts in a gradient of magenta, violet and blue, with flower finder patterns |
| `blueprint` | The drawing of an engineer: dark blue plus signs on pale blue paper, with notched finder patterns |
| `confetti` | Paper confetti in many colors, with finder patterns of beads |
| `morse` | The office of a telegraph: dahs in ink and dits in brass on paper tape, with telegraph keys as finder patterns |

#### Styles with their own picture

`QrStylePresets.themed` has the styles where everything has the same theme: the modules, the finder patterns and a
picture in the middle. `QrStylePresets.christmas`, `QrStylePresets.easter` and `QrStylePresets.halloween` have the five
styles of each holiday.

##### Christmas

|  |  |  |
|:---:|:---:|:---:|
| <img src="doc/images/preset_christmasPresents.png" width="250" alt="christmasPresents"><br>`QrChristmasStyles.presents`<br>Presents, baubles and stars, with wreaths and a Christmas tree | <img src="doc/images/preset_christmasSnow.png" width="250" alt="christmasSnow"><br>`QrChristmasStyles.snow`<br>Snowflakes and snowballs, with a snowman | <img src="doc/images/preset_christmasCandyCanes.png" width="250" alt="christmasCandyCanes"><br>`QrChristmasStyles.candyCanes`<br>Candy canes and peppermints |
| <img src="doc/images/preset_christmasLights.png" width="250" alt="christmasLights"><br>`QrChristmasStyles.lights`<br>Strings of light bulbs in many colors, with a golden bell | <img src="doc/images/preset_christmasGingerbread.png" width="250" alt="christmasGingerbread"><br>`QrChristmasStyles.gingerbread`<br>Cookies with icing, with a gingerbread man |  |

##### Easter

|  |  |  |
|:---:|:---:|:---:|
| <img src="doc/images/preset_easterEggs.png" width="250" alt="easterEggs"><br>`QrEasterStyles.eggs`<br>Painted eggs with bands | <img src="doc/images/preset_easterBunnies.png" width="250" alt="easterBunnies"><br>`QrEasterStyles.bunnies`<br>Bunnies and the prints of paws | <img src="doc/images/preset_easterChicks.png" width="250" alt="easterChicks"><br>`QrEasterStyles.chicks`<br>Chicks and nests, with a chick that comes out of an egg |
| <img src="doc/images/preset_easterFlowers.png" width="250" alt="easterFlowers"><br>`QrEasterStyles.flowers`<br>Flowers and tulips with chains of daisies | <img src="doc/images/preset_easterCarrots.png" width="250" alt="easterCarrots"><br>`QrEasterStyles.carrots`<br>Carrots and clover, with a basket of eggs |  |

##### Halloween

|  |  |  |
|:---:|:---:|:---:|
| <img src="doc/images/preset_halloweenPumpkins.png" width="250" alt="halloweenPumpkins"><br>`QrHalloweenStyles.pumpkins`<br>Pumpkins and vines, with a face that shines | <img src="doc/images/preset_halloweenGhosts.png" width="250" alt="halloweenGhosts"><br>`QrHalloweenStyles.ghosts`<br>Ghosts and mist | <img src="doc/images/preset_halloweenBats.png" width="250" alt="halloweenBats"><br>`QrHalloweenStyles.bats`<br>Bats and full moons |
| <img src="doc/images/preset_halloweenSpiders.png" width="250" alt="halloweenSpiders"><br>`QrHalloweenStyles.spiders`<br>Spiders on threads, with webs | <img src="doc/images/preset_halloweenCandies.png" width="250" alt="halloweenCandies"><br>`QrHalloweenStyles.candies`<br>Candies, candy corn and lollipops |  |

The picture hides some modules, so make the code with `QrStyle.encode`. It selects an error correction level, and if
necessary a larger code, that holds the picture. A code from `encodeQR` can give a `logoTooLarge` failure.

```dart
const style = QrChristmasStyles.presents;
final symbol = style.encode(text: 'https://example.com').valueOrNull;
if (symbol != null) {
  final svg = QrSvg.render(symbol, style: style).valueOrNull;
}
```

Each picture is a `QrEmblem`: a drawing that is sharp at each size. Use `QrLogo.emblem(.christmasTree)` to put one in
another style.

The tests check that each preset has no `QrStyleIssue`, and that the decoder reads it with each size from 2 to 12
pixels for each module, in steps of 0.5.

#### A logo

A `QrLogo` puts a picture in the middle of the code. The modules under the logo and its margin are not drawn, so the
error correction must repair them. `QrLogo.encode` finds a code that can:

```dart
final logo = QrLogo(image: logoPixels, size: 0.2); // a QrImage; or href: 'logo.svg' for SVG only
final symbol = logo.encode(text: 'https://example.com').valueOrNull;
if (symbol != null) {
  final png = QrPng.render(symbol, style: QrStyle(logo: logo)).valueOrNull;
}
```

- `size` is the side of the logo as a part of the side of the code, from 0.05 to 0.3. `margin` is the empty area
  around it, in modules, from 0 to 2. The picture keeps its proportions.
- The logo must not cover a finder pattern, a timing pattern or the format or version information. In each block, it
  must not cover more than a quarter of the error correction code words, which is half of what the block can repair.
  The other half stays for dirt and damage.
- `encode` tries each error correction level from the level of its options. Then, if the options have no version, it
  tries 10 larger versions at level H. If no code holds the logo, the result is a `logoTooLarge` failure.
  `QrStyle.draw` gives the same failure for a code that cannot hold the logo.
- `QrRaster` and `QrPng` draw the pixels of `image`. `QrSvg` uses `href`, or the pixels as a PNG `data:` URI.

The tests decode codes with logos of 0.1 to 0.3 for short and long texts.

#### A picture

A `QrPicture` shows a picture through the code. Each module gets the mean color of the part of the picture under it:

```dart
final style = QrStyle(
  modules: const QrModuleStyle(shape: .dot, size: 0.8),
  picture: QrPicture(image: photoPixels), // a QrImage
);
```

- A dark module becomes darker until its relative luminance is at most `darkLevel` (0.1). A light module becomes
  lighter until its relative luminance is at least `lightLevel` (0.55). The contrast ratio of the two levels must be
  at least 3.
- A square in the light color is under each module, and the shape in the dark color is on it. The finder patterns
  keep their own fill, and the picture replaces the fill of the modules.
- The middle of a picture that is not square fills the code. The quiet zone and the finder patterns stay on the
  background.
- The fill of the modules is a `QrCellColors`: one color for each module. `QrSvg` writes it as a `pattern` with a
  small PNG image, one pixel for each module.

`QrRaster.render` gives the pixels instead, as an RGBA `QrImage` of up to 4096 × 4096 pixels with smooth edges. A
`QrImage` is also the input of `QrDecoder`, so a test can make sure that a style can be read:

```dart
final image = QrRaster.render(symbol, style: style, size: 300).valueOrNull;
final texts = image == null ? null : QrDecoder.decode(image).valueOrNull?.map((r) => r.text);
```

`QrStyleCheck.of` finds what makes a style hard to scan. It gives a list of `QrStyleWarning`s, each with a
`QrStyleIssue` and a message:

| Issue | Cause |
|---|---|
| `lowContrast` | The contrast ratio of the dark and the light colors, with each end of each gradient, is less than 3 |
| `inverted` | A module color is lighter than a background color. Many scanners read only dark codes on light |
| `transparentBackground` | The code is easy to read only on a light surface |
| `smallModules` | The module size is less than 0.5 |
| `smallQuietZone` | The quiet zone is less than 2 modules |
| `invalidStyle` | A value of the style is not permitted |
| `logoTooLarge` | The error correction of the code cannot repair the modules under the logo |
| `notDecoded` | This decoder did not read the code with 6 or 3 pixels for each module, with or without a blur, or with 4.3 or 8.6 pixels for each module |

Give `decode: false` to skip the decodes, which take some milliseconds. Phone scanners are less tolerant than this
decoder, so test a printed code with real phones too.

`QrPng.render` gives a PNG file, and `QrPng.encode` writes any `QrImage` as a PNG file. The package has its own
encoder, with no other package.

`QrStyle.draw` gives a `QrDrawing`: layers of `QrPath`, in modules, each with one `QrFill`. `QrPath.visit` gives
the commands with the arguments of the Flutter `Path` methods, so a `CustomPainter` can draw the code. Each style keeps
the proportions of the finder patterns and a center of the correct color in each module. A module size out of 0.3–1, or
a negative quiet zone, is an `invalidOptions` failure.

### A generator in the browser

The [`site`](site) folder has a web page that makes styled codes. Pick the content, a ready-made style, the shapes,
the colors, a logo or a picture, then download the code as SVG or PNG. The page checks each code with
`QrStyleCheck`. It is pure Dart, compiled to JavaScript, and runs in the browser, so nothing that a person types
leaves the page. The page also makes each code of pure_codes, Micro QR and rMQR as SVG or PNG, with the text below a
barcode, and reads codes with the camera of the device. It can offer the signed APK of the example app with its digests: see
[the README of the app](example/README.md#build-a-signed-apk). Run `task site`, then serve `site/build` with any static web server.

### Wi-Fi, contacts and other content

A phone does more than open a link when the text of a code has a known format. `QrPayload` makes that text:

```dart
import 'package:pure_qr/pure_qr.dart';

void main() {
  final wifi = QrPayload.wifi(ssid: 'Home', password: 'secret');
  final code = switch (wifi) {
    QrSuccess(value: final text) => encodeQR(text: text).valueOrNull,
    QrFailure() => null,
  };
  print(code?.toBitmap().toASCII());
}
```

| Function | What the phone does | Text |
|---|---|---|
| `wifi` | Joins the network. `security` is `none`, `wep`, `wpa` (the default, also WPA2) or `wpa3` | `WIFI:T:WPA;S:Home;P:secret;;` |
| `sms` | Opens a text message | `SMSTO:+61400123456:Hello` |
| `phone` | Calls the number | `tel:+15550100` |
| `email` | Opens an email with a subject and a body | `mailto:a@example.com?subject=Hi` |
| `whatsapp` | Opens a WhatsApp chat. The number has the country code | `https://wa.me/61400123456?text=Hi` |
| `geo` | Opens a map | `geo:-33.8568,151.2153` |
| `contact` | Adds a contact | A vCard 3.0 |
| `event` | Adds a calendar event | An iCalendar event, with the times in UTC |

Each function returns a `QrResult<String>`. It is an `invalidOptions` failure if a value that the code needs is empty or
not permitted: for example a Wi-Fi network with no name, or an event that ends before it starts. The special characters
of each format get the necessary escapes.

## Read a code

### From an image file

The decoder reads raw pixels, so you can use any image loader. This example uses
[`image`](https://pub.dev/packages/image), which your app must add as a dependency:

```dart
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:pure_qr/pure_qr.dart';

void main() {
  final decoded = img.decodePng(File('qr.png').readAsBytesSync())!;
  final image = QrImage(
    width: decoded.width,
    height: decoded.height,
    data: decoded.convert(numChannels: 4).getBytes(order: img.ChannelOrder.rgba),
    format: ImageFormat.rgba,
  );

  switch (QrDecoder.decode(image)) {
    case QrSuccess(value: final codes):
      for (final code in codes) {
        print('${code.text} at ${code.bounds}');
      }
    case QrFailure(:final reason, :final message):
      print('Cannot decode the image: $reason, $message');
  }
}
```

`QrDecoder.decode` returns a `QrResult` with the list of the codes that it can read. The list is empty if the image has
no code. It skips a code that it cannot read.

| Failure reason | Cause |
|---|---|
| `invalidOptions` | A value of `QrResultImageOptions` is not valid |
| `invalidImage` | `data` is shorter than the size, `bytesPerRow` and `pixelStride` need |
| `imageTooSmall` | A side of the image is less than 40 pixels |

Use `QrDecodeOptions` to choose what `decode` returns:

```dart
// One result for each label, also if two labels have the same text.
final labels = QrDecoder.decode(image, options: const QrDecodeOptions(uniqueOnly: false));

// Stop when one code is found. This is much faster if one code is sufficient.
final first = QrDecoder.decode(image, options: const QrDecodeOptions(stopAtFirst: true)).valueOrNull?.firstOrNull;
```

| Option | Effect on `decode` | Default |
|---|---|---|
| `uniqueOnly` | Returns only one code for each text | `true` |
| `stopAtFirst` | Stops when it has one code. It first tries a fast search for the most prominent code | `false` |

### From a camera

`QrWorker` decodes in a background isolate, so the UI stays smooth. While it decodes one frame, it keeps only the newest
of the frames that arrive. This example uses the [`camera`](https://pub.dev/packages/camera) plugin of Flutter:

```dart
import 'package:camera/camera.dart' hide ImageFormat;
import 'package:pure_qr/pure_qr.dart';

Future<void> startScanning(CameraController controller, QrWorker worker) async {
  await controller.startImageStream((frame) async {
    final plane = frame.planes.first;
    final image = QrImage(
      width: frame.width,
      height: frame.height,
      data: plane.bytes,
      // Android: the first plane of YUV420 is the brightness. iOS: BGRA.
      format: frame.format.group == ImageFormatGroup.bgra8888 ? ImageFormat.rgba : ImageFormat.grayscale,
      bytesPerRow: plane.bytesPerRow,
    );

    switch (await worker.decodeFrame(image)) {
      case QrSuccess(value: final codes):
        for (final code in codes) {
          print('Found: ${code.text}');
        }
      case QrFailure(reason: QrFailureReason.superseded):
        // A newer frame replaced this frame.
        break;
      case QrFailure(:final message):
        print('Cannot decode the frame: $message');
    }
  });
}
```

Always give `bytesPerRow`, because many cameras add padding to each row. `ImageFormat.rgba` also reads BGRA: the
brightness gives the same weight to red and blue.

`decodeFrame` is for video, and `decode` is for single images:

- **`decode`** does all the searches on each image. A 1080p frame needs approximately 15 ms with no code in view, and 27 ms with
  one code.
- **`decodeFrame`** does the usual search on each frame, and divides the slow searches between the frames. A 1080p frame
  needs approximately 7 ms. Very small codes, pale codes, and codes in a shadow, on a bottle or with a covered corner are
  in the result of only some frames, so keep the codes of the last frames in your app. In 96 photos with the size of
  1080p, 5 frames read 145 of the 163 codes that `decode` read. Half of those frames needed less than
  13 ms, and 96% needed less than 33 ms.

With no worker, for example on the web, `QrVideoDecoder` does the same. Use one decoder for one video:

```dart
final video = QrVideoDecoder();

QrResult<List<QrDecodeResult>> readVideoFrame(QrImage frame) => video.decode(frame);
```

The `frameBudget` of `QrVideoDecoder` is the time for one frame. When it is over, the slow searches stop. The default is
16 ms. The fast search always reads all of the frame, so a frame with much detail or a slow phone needs more. In one of
three frames, the decoder can also finish the slowest step for one code.

Create one worker and use it for all the frames:

```dart
final worker = await QrWorker.spawn();
// Scan the frames.
await worker.dispose();
```

A request of the worker never completes with an error. It completes with a `QrFailure` if a newer frame replaced it
(`superseded`), if the worker is disposed (`workerDisposed`), or if the isolate had an unexpected problem
(`workerFailed`).

The [`example`](example) folder has a complete Android app with this code. It draws a box around each code on the
camera preview, keeps a list of the codes, shows the decode time and the frames per second, and lets you change the
options while the camera runs. Its "Create a code" page makes a styled code of each kind of content, in each style.

### Choose the resolution and the frame rate

Start with one of these settings, then measure on your phone:

| Use | Resolution | Options | Decode rate |
|---|---|---|---|
| Read one code: a ticket, a link, a Wi-Fi code | 720p | `stopAtFirst: true` | Auto, or 15 frames/s to save battery |
| Read every code in view: labels on a shelf | 480p | The defaults | Auto, or 5 frames/s |
| Read one small or far code | 1080p | `stopAtFirst: true` | Auto |

"Auto" means: decode the newest frame as soon as the last decode ends. `QrWorker` does this already, because it keeps
only the newest frame. The decode rate is then the number of decodes in one second, up to the rate of the camera,
which is usually 30 frames/s. A lower, fixed rate only saves battery and heat. Do not use 12 MP for video.

These are the decode times of one frame, as the median of 9 decodes with AOT, on two devices:

- **Desktop:** a computer with an AMD Ryzen 9 5950X. Other programs also used it a little.
- **Pixel 9a:** a phone, in a release build of a Flutter app, on the main isolate. These times are from version 2.0.0,
  before the decoder became faster.

| Video | Frame | `decodeFrame`, no code: desktop | One code, `stopAtFirst`: desktop | Pixel 9a | One code, all codes: desktop | Pixel 9a | No code in view: desktop | Pixel 9a |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 480p | 720×480 | 1.0 ms | 0.5 ms | 1.4 ms | 4.6 ms | 25 ms | 2.8 ms | 40 ms |
| 720p | 1280×720 | 2.5 ms | 1.3 ms | 4.0 ms | 12 ms | 97 ms | 6.3 ms | 126 ms |
| 1080p | 1920×1080 | 5.4 ms | 2.9 ms | 8.4 ms | 27 ms | 227 ms | 15 ms | 421 ms |
| 12 MP | 4000×3000 | 29 ms | 18 ms | 53 ms | 153 ms | 2,201 ms | 95 ms | 2,313 ms |

- **The background is important for `decode`.** The slow searches skip the parts with no contrast, so a wall or a table is
  fast. A frame with much detail, for example a shelf, needs much more time, also with no code in it.
  `stopAtFirst` makes a decode fast only when a code is in view.
- **The Pixel 9a was about 1.3 to 1.7 times slower** than the desktop with the same version. Older and cheaper phones can be much slower.
  The settings of the example app have a "Measure" button, which shows the decode time and the possible frame rate for
  each resolution on your phone.
- **The frames are generated:** a light background with a little noise, as a camera in good light, and codes that fill
  one third of the height. To measure them on your computer, run `task benchmark:video`. The phone ran the same
  benchmark in an app.

### Many images with no worker

If you decode many images in one isolate, use one `QrDecoderState` to reuse the large buffers. This gives the garbage
collector less work. Do not share a state between isolates. `QrWorker` already has its own state.

```dart
final state = QrDecoderState();

QrResult<List<QrDecodeResult>> readFrame(QrImage frame) => QrDecoder.decode(frame, state: state);
```

### Pixels with padding

`QrImage` calculates the layout of the pixels from `format`. If your data is different, set these two values:

```dart
final image = QrImage(
  width: width,
  height: height,
  data: bytes,
  format: ImageFormat.rgb,
  bytesPerRow: 2048, // Each row starts 2048 bytes after the previous row.
  pixelStride: 4, // Each RGB pixel uses 4 bytes.
);
```

### The image of the code

The options can ask for an image of each code:

```dart
final codes = QrDecoder.decode(
  image,
  options: const QrDecodeOptions(
    resultImage: QrResultImageOptions(mode: QrResultImageMode.crop, padding: 8, maxDimension: 256),
  ),
).valueOrNull ?? const <QrDecodeResult>[];

for (final code in codes) {
  final crop = code.resultImage!;
  print('${crop.width}×${crop.height} pixels, ${crop.data.length} bytes');
}
```

| `mode` | Image | `format` |
|---|---|---|
| `none` (default) | No image | Any |
| `crop` | The part of the source around the code | `source`, `grayscale`, `rgba` |
| `normalized` | The code without perspective, one pixel for each module | `grayscale`, `rgba`, `binary` |
| `modules` | The modules that were decoded, one pixel for each module | `grayscale`, `binary` |
| `full` | The whole source image | Any |

The default `format` is `source`, so set it for `normalized` and `modules`. `padding` applies only to `crop`.
`maxDimension` makes a large image smaller, but never makes an image larger.

## Micro QR and rMQR

These are two smaller relatives of the QR code, with one large finder pattern instead of three. They have their own functions,
because a reader for QR codes does not read them, and many phones do not read them either.

| | Micro QR | rMQR |
|---|:---:|:---:|
| Example | <img src="doc/images/micro_qr.svg" width="90" alt="A Micro QR code"> | <img src="doc/images/rmqr.svg" width="260" alt="An rMQR code"> |
| Standard | ISO/IEC 18004 | ISO/IEC 23941 |
| Shape | A square of 11 to 17 modules | A rectangle, from 27 x 11 or 43 x 7 to 139 x 17 modules |
| Maximum | 35 digits, 21 capitals or 15 bytes | 361 digits, 219 capitals or 150 bytes |
| Error correction | `low`, `medium`, `quartile`; the size M1 has none | `medium`, `high` |

```dart
import 'package:pure_qr/pure_qr.dart';

void main() {
  // The smallest size, with the highest error correction that fits in it.
  final micro = encodeMicroQr(text: 'LOT-4711').valueOrNull;
  // Choose the height for a narrow label. The function selects the width.
  final narrow = encodeRmqr(text: 'https://example.com/p/4711', height: 7).valueOrNull;
  print('${micro?.name} and ${narrow?.name}'); // M3 and R7x99
  print(narrow?.toSvg());
}
```

`CompactQrDecoder` reads them. Use `formats` to look for only one kind:

```dart
void readCompact(QrImage image) {
  final codes = CompactQrDecoder.decode(image, formats: {.micro}).valueOrNull;
  for (final code in codes ?? const <CompactQrResult>[]) {
    print('${code.text}, ${code.name} at ${code.corners}');
  }
}
```

- The code can have any angle. It can be in a mirror, or light on a dark background. One image can have many codes.
- The finder pattern must be complete. A sticker or a scratch on it stops the reader.
- The styles, `QrWorker` and `QrCodec` are only for QR codes.
- The reader has tests with drawn images and with simulated photos, but not with photos of printed codes.

## Errors

pure_qr never throws. Each operation that can fail returns a `QrResult`, which is a `QrSuccess` with a value or a
`QrFailure` with a `reason` and a `message`. A `switch` on a `QrResult` must handle both cases, so the analyzer tells you
if you forget the failure:

```dart
final text = switch (QrDecoder.decodeBitmap(modules)) {
  QrSuccess(:final value) => value.text,
  QrFailure(:final reason) => 'No text: $reason',
};
```

Use `valueOrNull` if the cause of a failure does not matter, and `map` to change the value of a success.

## Replace the codec in your tests

`encodeQR` and `QrDecoder` are static, so a test cannot replace them. `QrCodec` has one method to encode and one method
to decode. Give it to your class:

```dart
class TicketPrinter {
  const TicketPrinter({this.codec = const QrCodec()});

  final QrCodec codec;

  Bitmap? print(String id) => codec.encode(text: id).valueOrNull?.toBitmap();
}
```

Then a test gives its own class, or a mock of a package such as [`mocktail`](https://pub.dev/packages/mocktail):

```dart
class FakeCodec extends Fake implements QrCodec {
  @override
  QrResult<QrSymbol> encode({required String text, QrOpts? opts}) => const QrFailure(.textTooLong);

  @override
  QrResult<List<QrDecodeResult>> decode(
    QrImage image, {
    QrDecoderState? state,
    QrDecodeOptions options = const QrDecodeOptions(),
  }) => const QrFailure(.imageTooSmall);
}
```

`Fake` comes from `package:test`. It lets you implement only the methods that the test needs. `QrWorker` can be
implemented in the same way.

## API overview

| Symbol | Purpose |
|---|---|
| `encodeQR` | Encodes text to a `QrResult<QrSymbol>` |
| `QrStyle`, `QrModuleStyle`, `QrFinderStyle`, `QrModuleShape`, `QrFinderShape` | The look of a styled code |
| `QrDrawing`, `QrLayer`, `QrPath`, `QrFill` | A styled code as layers of paths |
| `QrSvg` | A styled code as SVG text: `render`, `of` |
| `QrRaster` | A styled code as RGBA pixels: `render`, `of` |
| `QrStylePresets` | Ready-made styles: `all`, and `themed` with a picture in the middle |
| `QrChristmasStyles`, `QrEasterStyles`, `QrHalloweenStyles` | The styles for Christmas, Easter and Halloween |
| `QrLogo`, `QrLogoLayer`, `QrEmblem` | A picture in the middle of a styled code, and the ready-made pictures |
| `QrPicture`, `QrCellColors` | A picture that shows through a styled code, and a fill with one color for each module |
| `QrStyleCheck`, `QrStyleIssue`, `QrStyleWarning` | The problems that make a styled code hard to scan |
| `QrPng` | A styled code, or a `QrImage`, as a PNG file: `render`, `encode` |
| `QrSymbol`, `QrModuleRole`, `QrBlock` | The encoded code: `toBitmap`, `toImage`, `toSvg`, `isDark`, `roleAt`, `codeWordAt`, `blockAt`, `blocks` |
| `QrCodec` | `encode` and `decode` as methods, which a test can replace |
| `QrOpts` | The options of `encodeQR` |
| `QrPayload`, `QrWifiSecurity` | The text of a Wi-Fi network, a message, a call, an email, a map position, a contact or an event |
| `Bitmap` | A grid of modules: `get`, `width`, `height`, `scale`, `border`, `toASCII`, and `parse` to read `toString` |
| `QrImage` | The pixels to decode: `width`, `height`, `data`, `format`, `bytesPerRow`, `pixelStride` |
| `QrDecoder` | Decodes the codes of an image (`decode`), or the modules of one code (`decodeBitmap`) |
| `QrDecodeResult` | `text`, `corners`, `bounds`, `points`, `version`, `size`, `ecc`, `mask`, `moduleSize`, `resultImage` |
| `QrDecodeOptions`, `QrResultImageOptions` | Choose which codes to return, and ask for an image of the code |
| `QrResultImage` | The image of the code, and its `sourceRect` in the source |
| `encodeMicroQr`, `encodeRmqr`, `CompactQrSymbol` | Encode text to a Micro QR code or an rMQR code: `toBitmap`, `toImage`, `toSvg`, `isDark` |
| `CompactQrDecoder`, `CompactQrResult`, `CompactQrFormat` | Decodes the Micro QR codes and rMQR codes of an image |
| `QrDecoderState` | Buffers to reuse between decodes |
| `QrVideoDecoder` | Decodes the frames of a video in much less time for each frame: `decode`, `frameBudget` |
| `QrWorker` | Decodes in a background isolate: `spawn`, `decode`, `decodeFrame`, `dispose` |
| `QrResult`, `QrSuccess`, `QrFailure`, `QrFailureReason` | The result of an operation that can fail |

## How it works

You do not need this section to use the package. It is for readers who want to know what happens between the text and the
pixels.

A QR code is a square grid of **modules**, which are dark or light. Three large squares, the **finder patterns**, show
where the code is and which way is up. The **timing patterns** are lines of alternating modules between them, and the
small **alignment patterns** help to correct a distorted image. The other modules contain the data, the error correction,
and a few bits that describe the code.

### From text to a code

```mermaid
flowchart TD
    text(["Text"]) --> mode["Choose the encoding: numeric, alphanumeric or byte"]
    mode --> version["Choose the smallest version that fits the text"]
    version --> words["Pack the text in code words of 8 bits, and fill the rest"]
    words --> rs["Split them in blocks and add Reed-Solomon error correction"]
    rs --> mix["Interleave the blocks"]
    mix --> draw["Draw the fixed patterns, then the code words in a zigzag"]
    draw --> mask["Try the 8 masks and keep the one with the lowest penalty"]
    mask --> symbol(["QrSymbol"])
    symbol --> bitmap["toBitmap adds the border and the scale"]
    symbol --> styled["QrStyle draws shapes and colors"]
```

- **Encoding and version.** Digits need fewer bits than letters, and letters fewer than bytes. The encoding and the error
  correction level thus decide how much text each of the 40 sizes can hold.
- **Error correction.** Reed-Solomon adds code words from which a reader can calculate the damaged ones. The level `low`
  repairs about 7% of the code words, and `high` about 30%.
- **Interleaving** spreads the words of each block over the code. A stain then damages a few words of many blocks, and
  not all the words of one block.
- **Masks.** A mask inverts some modules in a regular pattern. It prevents large areas of one color and shapes that look
  like a finder pattern. The penalty measures how much of these a code still has.

### From pixels to text

`decode` searches for codes in several forms of the image, because a code can be clear in one form and not in
another. It creates the next form only when it needs it, so `stopAtFirst` can save much work.

```mermaid
flowchart TD
    pixels(["Pixels"]) --> gray["Calculate the brightness"]
    gray --> form["Make the next form of the image in black and white"]
    form --> finders["Find the finder patterns"]
    finders --> trios["Group them in threes that can be one code"]
    trios --> sample["Correct the perspective and read each module"]
    sample --> info["Read the version, the mask and the error correction level"]
    info --> repair["Remove the mask and repair the code words"]
    repair --> check{"Did the repair succeed?"}
    check -- Yes --> result(["Text, bounds and properties"])
    check -- "No: next three patterns" --> trios
    result -- "Look for more codes" --> trios
    trios -- "No more groups" --> form
    form -- "No more forms" --> bend["Bend the grid, then try groups of two"]
    bend --> sample
```

- **Black and white.** The limit between dark and light is different for each block of 8×8 pixels, so a shadow on the
  photo does not hide a code.
- **Forms of the image.** The first form has the full size. The next forms are smaller copies for large codes, a more
  sensitive limit for pale codes, negatives for light codes on a dark background, and copies without noise. The last
  forms have brighter shadows or two times the size, for codes in the dark and for codes with very small modules. They
  leave out the parts of the image with no contrast.
- **Finder patterns.** A line through the center of a finder pattern crosses dark, light, dark, light and dark parts with
  the widths 1:1:3:1:1. This is true at every angle, so the decoder can find a rotated code.
- **Groups of three.** Many groups in a photo with many codes are not one code. The distances, the angle and the timing
  patterns reject most of them before the decoder reads the modules.
- **Perspective.** The centers of the three patterns and a fourth point, usually an alignment pattern, give the position
  of every module, also if the camera saw the code from the side. Paper is not always flat, so `decode` also reads a
  code of version 7 or larger in cells, with an alignment pattern at the corners of each cell.
- **Second and third pass.** If some finder patterns are not in a code after all the forms, `decode` tries them
  again. It bends the grid until the fixed patterns have the correct colors and each module has one color. This reads
  codes on bottles. If the code is not sharp, it calculates how much light each module gets from its neighbors, and
  removes it. Then it takes the patterns in pairs, and searches the third pattern, which can be
  dirty, covered or outside the photo.
- **Repair.** Reed-Solomon corrects the wrong modules. If there are too many, the group is not a code or the code is too
  damaged, and the decoder continues with the next group.

With `stopAtFirst`, `decode` first tries a simpler search: it uses only the image at its full size and its negative, and
reads the most prominent code. If that search reads no code, `decode` continues with the passes above.

## Performance

pure_qr and the JavaScript [`qr`](https://github.com/paulmillr/qr) are on par. Their times are in the same range for
each workload, and the order can change from one computer to another. Both libraries encode the same text and decode
the same pixels. Lower is better.

| Workload | pure_qr, JIT | pure_qr, AOT | `qr`, Node |
|---|---:|---:|---:|
| Encode version 1 (11 characters) | 0.006 ms | 0.005 ms | 0.006 ms |
| Encode version 22 (768 bytes) | 0.141 ms | 0.123 ms | 0.165 ms |
| Encode version 40 (768 bytes) | 0.393 ms | 0.366 ms | 0.398 ms |
| Decode version 1 (100×100) | 0.032 ms | 0.033 ms | 0.049 ms |
| Decode version 22 (218×218) | 0.298 ms | 0.305 ms | 0.464 ms |
| Decode version 40 (362×362) | 0.798 ms | 0.808 ms | 1.211 ms |

- **JIT** is `dart run` and the debug mode of Flutter. **AOT** is a compiled program and the release mode of Flutter.
- Each time is the average of one operation in 1 second, and the median of 5 rounds. The decode of pure_qr uses
  `stopAtFirst`, because `qr` also reads one code.
- A reused `QrDecoderState` gave almost the same times. It saves memory allocations, not time.
- Versions: Dart 3.14.2, Node 25.2.1, and `qr` at commit
  [`0ba1015`](https://github.com/paulmillr/qr/commit/0ba1015), 5 commits after 0.7.2.

The times depend on the computer. To measure them on yours, install git and Node.js 22.18 or later, then run:

```bash
task benchmark:compare
```

### Codes in photos

`decode` reads 1188 of the 1227 marked codes (97%) in the photos of [BoofCV](https://boofcv.org). The photos are
difficult on purpose. The time is for one photo, with JIT (`dart run`).

| Photos | Codes read | Time |
|---|---:|---:|
| `lots`: many codes in one photo | 420 of 420 (100%) | 783 ms |
| `rotations` | 132 of 132 (100%) | 192 ms |
| `brightness` | 84 of 84 (100%) | 640 ms |
| `close` | 40 of 40 (100%) | 489 ms |
| `noncompliant` | 26 of 26 (100%) | 113 ms |
| `shadows` | 20 of 20 (100%) | 232 ms |
| `monitor`: a code on a screen | 17 of 17 (100%) | 968 ms |
| `bright_spots` | 94 of 96 (98%) | 711 ms |
| `high_version`: codes with many modules | 36 of 37 (97%) | 163 ms |
| `curved` | 58 of 60 (97%) | 347 ms |
| `nominal` | 75 of 78 (96%) | 178 ms |
| `glare` | 50 of 53 (94%) | 238 ms |
| `blurred` | 55 of 63 (87%) | 489 ms |
| `perspective` | 30 of 35 (86%) | 50 ms |
| `pathological` | 18 of 23 (78%) | 8 ms |
| `damaged` | 33 of 43 (77%) | 308 ms |

The average is 331 ms for one photo. Many of the photos have 12 megapixels. The largest weakness is a code on crumpled
paper. To measure this on your computer, run:

```bash
task fixtures
task benchmark:detection
```

### Many codes in one image

`decode` has no limit on the number of codes. These images have one code in each cell of a grid, each at a random
angle and with a random module size. The codes are sharp, so the time shows the speed of the search. The time is the
median of 3 reads, with AOT.

| Image | Codes | Module size | Codes read | Time |
|---|---:|---:|---:|---:|
| 12 megapixels | 130 | 3–5 px | 130 | 243 ms |
| 12 megapixels | 520 | 3–5 px | 520 | 472 ms |
| 12 megapixels | 825 | 2.5–4 px | 825 | 555 ms |
| 12 megapixels | 1,850 | 1.5–2.4 px | 1,849 | 1,663 ms |
| 48 megapixels | 3,300 | 2.5–4 px | 3,300 | 2,338 ms |

No result was wrong. The time increases in proportion to the number of codes. In a photo, give each module at least 3
pixels, because blur and perspective make small modules hard to read. To measure this on your computer, run:

```bash
task benchmark:many
```

## Other codes

The package [pure_codes](https://pub.dev/packages/pure_codes), in this repository, has the codes that are not QR codes. pure_qr does not depend
on it.

## Development

Install the tools of `.tool-versions`. The checks are tasks of [task](https://taskfile.dev/installation):

```bash
task fixtures   # Get the git submodules with the test fixtures (one time)
task check      # Run every check: format, analysis, imports, style, workflows and tests
task coverage   # Run the tests and write coverage/lcov.info
task images     # Draw the images of the styles in the README again
task benchmark  # Run the benchmarks of pure_qr
task benchmark:detection  # Count the codes that QrDecoder.decode reads in photos
task benchmark:many       # Time QrDecoder.decode on images with hundreds or thousands of codes
task benchmark:video      # Time QrDecoder.decode and QrVideoDecoder.decode on camera frames from 480p to 12 MP
task example    # Check the Android example app (needs Flutter)
task codes      # Check the package pure_codes, in the folder pure_codes
task site       # Check the web page in site, and build it to site/build
```

The tests cover 99% of the lines of `lib`. [AGENTS.md](AGENTS.md) has the rules of the workflow, and
[GUIDELINES.md](GUIDELINES.md) has the rules of the code.

## Credits

- [Paul Miller's qr](https://github.com/paulmillr/qr): the TypeScript generator and reader that this package ports.
- [Yomu](https://github.com/rebaz94/yomu): the Dart reader that the detection comes from.

## License

[MIT](LICENSE)
