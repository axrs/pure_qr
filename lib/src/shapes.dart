/// The shape of a dark module.
enum QrModuleShape {
  /// A square.
  square,

  /// A circle.
  dot,

  /// A square with round corners.
  rounded,

  /// A square that stands on a corner.
  diamond,

  /// A square that joins the dark modules next to it, with round outer corners.
  connected,

  /// A bar for each horizontal line of dark modules, with round ends.
  horizontalBars,

  /// A bar for each vertical line of dark modules, with round ends.
  verticalBars,

  /// Slanted strokes of a crayon that go a little out of the module, as a picture that a child colors.
  crayon,

  /// The traces of a circuit board between the dark modules next to each other, with a pad at each end.
  circuit,

  /// Dots that become larger and smaller in waves from the center of the code.
  ripple,

  /// An X of two threads, as in cross-stitch.
  crossStitch,

  /// A square with cut corners.
  octagon,

  /// 3 x 3 small squares, as the pixels of a screen.
  pixel,

  /// A heart.
  heart,

  /// A plus sign, as a mark on the drawing of an engineer.
  plus,

  /// A rectangle that turns by a different angle in each module, as paper confetti.
  confetti,

  /// Morse code: a dah for each 3 dark modules in a line, and a dit for each other one.
  ///
  /// The dahs have the fill, and the dits have the accent fill.
  morse,

  /// Presents of 2 x 2 or 2 x 1 modules with ribbons. A single module is a bauble or a star.
  ///
  /// Some have the fill and the others have the accent fill. The ribbons and the caps have the detail fill.
  gifts,

  /// Snowflakes, and some snowballs in the accent fill.
  snowflakes,

  /// Candy canes for the vertical lines of dark modules, and peppermints in the accent fill for the single modules.
  ///
  /// The stripes have the detail fill.
  candyCanes,

  /// Light bulbs, with caps and a wire in the accent fill.
  lights,

  /// Cookies of 2 x 2 or 2 x 1 modules with dots of icing in the detail fill, and hearts in the accent fill for the
  /// single modules.
  gingerbread,
}

/// The shape of the ring or of the center of a finder pattern.
enum QrFinderShape {
  /// A square.
  square,

  /// A square with round corners.
  rounded,

  /// A circle.
  circle,

  /// A square with round top left and bottom right corners.
  leaf,

  /// A square with edges that are not straight, as if drawn by hand.
  sketch,

  /// A square with cut corners.
  octagon,

  /// A small square for each module, with a narrow gap between them.
  pixel,

  /// A flower with 8 round petals.
  flower,

  /// A square with a square notch in each corner.
  notched,

  /// A bead for each module, as a string of beads.
  beads,

  /// A ring of the dits and dahs of Morse code, and the knob of a telegraph key as the center.
  ///
  /// The dits and the top of the knob have the accent fill.
  telegraph,

  /// A wreath of leaves with berries and a bow, and a present as the center.
  ///
  /// The berries, the bow and the ribbon have the accent fill.
  wreath,

  /// A circle with snowflakes in the accent fill, and a large snowflake as the center.
  snow,

  /// A ring of candy with light gaps, and a peppermint as the center. Some stripes have the accent fill.
  peppermint,

  /// A square wire with light bulbs in the accent fill, and a bauble with a star as the center.
  garland,

  /// A cookie with dots, and a cookie with a heart as the center. The dots and the heart have the accent fill.
  cookie,
}
