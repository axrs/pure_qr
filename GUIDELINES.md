# Code guidelines

How code in pure_qr is shaped. [AGENTS.md](AGENTS.md) has the rules of the workflow; this page has the rules of the code that are a matter of style rather than design.

The rules are the same as in cadence, with the examples and the limits of this package. Where a [hot path](#hot-paths) needs another form, that section says what is allowed. `tool/style_baseline.json` lists the code that does not obey the rules yet.

## Public functions are a list of named steps

Write a public function like Clojure's thread macros:

```clojure
(->> x (step1 y) (step2 b) (step3 c))
```

The public function reads top to bottom as a short list of steps. Each step is a private function (or method) whose name says what it does. The details live in the steps, not in the public function. A reader learns what the function does from the public function alone, and reads a step only to learn how.

```dart
QrResult<QrSymbol> encodeQR({required String text, QrOpts? opts}) {
  final options = opts ?? const QrOpts();
  if (options.problem case final problem?) return QrFailure(.invalidOptions, problem);
  final encoding = options.encoding ?? QrInfo.detectType(text);
  final segment = Segment.encode(text, type: encoding, encoder: utf8ToBytes);
  if (segment == null) return QrFailure(.unsupportedText, 'the encoding ${encoding.name} cannot hold the text');
  final version = options.version ?? _smallestVersion(segment, options.ecc);
  if (version == null || !segment.fits(version: version, ecc: options.ecc)) {
    return QrFailure(.textTooLong, 'the text does not fit in version ${version ?? 40} with ${options.ecc.name} ecc');
  }
  final data = encodeBytes(segment, version: version, ecc: options.ecc);
  final (:code, :mask) = drawBestCode(version: version, ecc: options.ecc, data: data, maskIdx: options.mask);
  return QrSuccess(symbolOf(code, version: version, ecc: options.ecc, mask: mask));
}
```

The form of the list is free: plain statements are fine, and so is a chain of `map`, `where` and `fold` where it reads better.

What to avoid is one public function that does everything inline: the loop over the versions, the border and the scale between the calls to the steps.

- **The public function is the outline.** Each line is one step, at one level of detail. Don't mix a call to a step with the inline details of another.
- **Name the step for what it does**, as a verb: `_readInfoBits`, `_splitBlocks`, `_applyLayout`. The list of steps must read like the description of the function.
- **One thing per step.** See [Functions are small and do one thing](#functions-are-small-and-do-one-thing).
- **Thread last.** The value that comes from the step before is the last argument of the next step. See [Argument order](#argument-order).
- **Statements or a chain, whichever is clearer.** Use local variables with plain names. Avoid deep nesting such as `step3(step2(step1(x)))`.
- **Steps are private** (`_name`) unless another library needs them. A step that is public for tests is a sign that the step belongs in its own unit.
- **Keep the list short.** If a function has more than about seven steps, group some of them into a named step that is itself a list of steps.

Small functions with no steps (a getter, a one-line mapping) stay as they are. The pattern is for functions with more than one step, not a rule to wrap every expression.

## Functions are small and do one thing

Every function, public or private, does **one thing**, and its body fits easily on a screen.

- **One thing.** A function reads, checks, decides, maps or writes; it does not do two of them. If you cannot name it without "and", or it works at two levels of detail, split it. A flag argument that picks between two behaviours is two functions.
- **A ceiling of 20 lines.** Keep the body of a function at 20 lines or fewer, as `dart format` writes it: count from the line after the opening `{` (or `=>`) to the line before the closing `}`, with blank lines and comments inside the body. Most functions are much shorter. `task style` checks this.
- **Split, don't squeeze.** When a body grows past the ceiling, extract named steps. Don't join lines, shorten names or drop the comments to get under it.
- **Shallow.** One level of nesting is normal and two is the most. A nested loop over `y` and `x` counts as one level. A loop body or a branch with more than a few lines becomes a named step.
- **Where practical.** Some bodies are long by nature and are clearer whole: an exhaustive `switch` with one short line per case, a table of constants, a builder that lists the fields of a large record, or a [hot path](#hot-paths). A test body follows the same ceiling; move the setup to a helper or a `setUp`.

## Prefer small pure functions

Where possible, a step is a small **pure** function: its result depends only on its arguments, and it changes nothing outside itself. It reads no global and no field that can change, and it mutates none of its arguments. Encoding and decoding need no clock and no I/O, so most steps can be pure.

- **Push the effects to the edges.** The messages of `QrWorker`, the log and the buffers of `QrDecoderState` stay in a few steps of the public function. The steps between them are pure.
- **Pass in what changes.** Give a step the value as an argument instead of reading a field inside it.
- **Return, don't mutate.** Return a new value instead of changing an argument or a field. A private step may change an argument for performance: see [Immutability is preferred](#immutability-is-preferred).
- **Small.** A pure step does one thing and stays under the 20-line ceiling; most are a few lines.
- **Static or top-level.** A pure step needs no `this`: make it a private top-level function or a `static` method, so that the reader sees that it reads no state.
- **Easy to test.** A pure function is tested with arguments and a result, with no fakes. If a private pure step has enough logic to need its own tests, move it to its own library as a public function, and test it there.

## Hot paths

The loops over pixels, modules and code words run up to millions of times for one image. There, speed comes before the other rules of this page. A hot path may:

- have a body of more than 20 lines, when a split costs a call for each pixel;
- change an internal argument or a buffer in place, and reuse the buffers of `QrDecoderState` (see [Immutability is preferred](#immutability-is-preferred));
- use an index loop instead of `map`, `where` or a collection literal;
- read `Uint8List`, `Uint32List` and the packed words of `Bitmap` directly.

In return:

- **Measure.** Run `task benchmark` before and after, and keep the slower-to-read form only if it is faster. Don't guess.
- **Keep it local.** The public function around the hot path still reads as a list of steps.
- **Explain it.** A comment says why the code has this form.
- **Don't allocate in the loop.** Make lists, records and closures before the loop. Wrap a log message in the closure of `qrLog`, and don't call `qrLog` for each pixel.
- **Copy a list, don't make a view of it.** Use `sublist`, not `sublistView` or `view`. When a compiled program has a view of a `Uint8List` or a `Uint32List`, the compiler makes other reads of such lists slower: one view in the encoder made the decoder need 50% more time.
- **Work on many values at the same time.** First pack them in a 32-bit word: 32 modules in `penalty.dart` and `despeckle.dart`, 4 pixels in `block_measurer.dart`. This is fast on each platform.
- **Use SIMD where a benchmark shows a gain.** Try `Int32x4` and `Float32x4` on a new hot path, and compare the time of the full decode or encode, not only of the loop. Keep SIMD only if the full time is clearly shorter and the output is the same. It must not make the web slower: JavaScript has no SIMD, and there the loop of `despeckle` was 8 times slower. `Int32x4` has no shift, no minimum and no multiplication, and bytes are slow to load into a `Float32x4`. At this time `lib` has no SIMD: in `despeckle` it saved less than 1% of `decodeMulti`, and in `measureBlocks` it was 1.6 times slower than packed words.
- **Mind the web.** In JavaScript, bitwise operators give 32-bit results and an `int` is exact only to 2^53. Keep words at 32 bits, and mask them with `0xFFFFFFFF`.

## Argument order

Positional arguments go from the **oldest to the newest**: the argument that lives longest comes first, and the data that the function works on comes last.

| Position | What | Lives for | Examples |
|---|---|---|---|
| First | Options and configuration | Many calls | `options`, `ecc`, `version` |
| Middle | State and context | One image or one code | `state`, `bitmap`, `template` |
| Last | The data | One step | `row`, `trio`, `block`, `text` |

```dart
int _smallestVersion(ErrorCorrection ecc, EncodingType encoding, String text) => …;
Bitmap _withBorder(int border, Bitmap code) => …;
```

Data last lets the older arguments be bound once and the function be used as a step: `rows.map((row) => _countBoxes(masks, row))`.

- **A maximum of three positional arguments**, also in private functions. If a function needs more, make the rest named. Mark a named argument `required` unless it has a sensible default. `task style` checks the maximum.
- **Prefer named over positional when the meaning is not clear from the type.** Two `int`s side by side are a reason to name them: `x` and `y`, or `width` and `height`.
- **Optional arguments are named**, never positional (`[…]`).

**Exceptions.** The public API uses named arguments, and it does not change: `encodeQR(text: …)`, `get(x: …, y: …)`. Where a function is about one value, that value is positional and comes first: `QrDecoder.decode(image, state: …, options: …)`. The steps that such a function calls use data last.

## Errors

Dart does not make a caller handle an exception, so the package never throws. `task style` fails on a `throw` or a `rethrow` in `lib`.

- **A public operation that can fail returns a `QrResult`:** a `QrSuccess` with the value, or a `QrFailure` with a `QrFailureReason` and a message that tells what failed. A caller reads it with an exhaustive `switch`.
- **Wrong use by the caller is a failure too:** a negative padding, a version outside 1 to 40. Give it the reason `invalidOptions`, `invalidImage` or `invalidBitmap`. An options class has a `problem` getter that describes the first value that is not valid.
- **A constructor cannot fail.** Make the value safe (a `Bitmap` with a negative side has no modules), or use a static method that returns a `QrResult`, such as `Bitmap.parse`.
- **An internal step returns `null`** when it cannot continue, for example a trio that is not a code. The caller then tries the next strategy. Use a `QrResult` inside the package only if the caller needs the reason.
- **A precondition is a documented contract**, not a check: "Make sure that the segment fits in the code." The public function checks its input before any work, so that the internal steps get valid values.
- **Catch only what a platform library throws**, with a type, and say in a comment why. A new failure of the package gets a value of `QrFailureReason`.
- **Document it.** The doc comment of a public function says which reasons it gives and when.

## Types

### Make illegal states unrepresentable

Model a value so that a wrong combination cannot be built. Use an enum or a sealed class with one subtype for each case, and an exhaustive `switch` expression to read it, instead of nullable fields, a `bool` flag or an enum next to fields that only some of its values use.

```dart
int bytesPerPixel(ImageFormat format) => switch (format) {
  .rgb => 3,
  .rgba => 4,
  .grayscale => 1,
};
```

Wrap values that belong together in a record or a small type: a point, not two `double`s. A function that takes two points cannot get its coordinates swapped.

Don't add a `default` or a `_` case to a `switch` over an enum: without it, the analyzer finds each `switch` that a new value breaks.

### Immutability is preferred

Prefer values that do not change. The public API always obeys this: a public function never changes an argument of the caller, except for an object whose purpose is to change, such as a `Bitmap` or a `QrDecoderState`.

**Internal arguments may be mutable for performance.** A function that is private, or that `lib/pure_qr.dart` does not export, may change an argument: for example a list of runs, a buffer, or the `Bitmap` that it draws into. The conditions are:

- The change cannot be seen through the public API. The caller inside the package made the object, or owns it.
- A new object for each call costs time or memory, as in a loop over rows, blocks or modules.
- The signature shows it: name the argument for its role (`out`, `runs`, `found`), or say in the doc comment that the function writes to it.

For the rest:

- Fields are `final`, and a class with only final fields has a `const` constructor. A mutable class, such as `Bitmap` or `QrDecoderState`, needs a reason.
- No setters. To change a value, return a new one: a new object or a new list.
- Don't keep a reference to a mutable collection of the caller: copy it.
- Locals are `final` unless they must change.

`QrImage` and `QrResultImage` hold the pixel buffer of the caller with no copy, because a copy of each video frame is expensive. Don't write to that buffer.

### Strive for no `dynamic`, no unchecked casts and no `!`

Aim for none, but don't contort the code to get there.

- **Prefer `Object?` to `dynamic`,** and narrow it with a pattern.
- **Prefer a pattern or a promoted local to `as` and `!`:** `if (scale case final factor? when factor > 1)`.
- **Use `as` and `!` where a check just before proves the type,** or where the analyzer cannot see that a value is not null.
- **Keep them few and local.** If you need one, keep it inside a small private step. The messages between the isolates in `worker.dart` are untyped maps. Read them in one private step, and give typed values to the rest of the code.

## Control flow

### Guard clauses and early return

Handle the failure and the special cases first, and return. The main path comes last, with no indentation. Don't write `else` after a `return`; `task style` checks this.

### Command–query separation

A function either answers a question or changes state; it does not do both. A function that changes state returns at most the identity of what it made. A `get…` or `is…` never writes.

### Expressions over accumulation

Outside a hot path, prefer an expression that builds the value at once to a mutable variable that a loop fills:

- a `switch` expression instead of a `switch` statement that assigns a variable;
- collection `if` and `for` in a literal instead of `add` calls;
- `map`, `where`, `expand` and `fold` instead of a loop that appends.

A loop is fine when it is clearer, for example when it stops early or has more than one result.

## Names and constants

### Names that reveal intention

- Name a thing for what it means, not for its type: `moduleSize`, not `value`; `candidates`, not `list`.
- Write words in full. Abbreviations are only the ones of the QR standard and of common Dart use: `ecc`, `rs`, `gf`, `rgb`, `x`, `y`, `opts`.
- A boolean reads as a statement: `isInverted`, `hasBorder`.
- A function is a verb (`findFinder`), a value is a noun (`finder`), a converter starts with `to` (`toBitmap`).
- One word for one concept: a `module` is a cell of the QR code, and a `pixel` is a cell of the image. Don't mix them.
- **Siblings use the same names.** Code that does the same job names the same things the same way: the encoder and the decoder, `decode` and `decodeMulti`, `QrDecoder` and `QrWorker`. Before you name a new thing, look at what its siblings call it.

### Named constants, no magic numbers

Give a threshold or a limit a name and a comment that tells where it comes from: the QR standard, the project that the code was ported from, or a measurement. Put it next to the code that owns it. `0`, `1` and `-1` in an obvious use need no name.

## Objects and files

### Talk to the nearest object

Don't reach through other objects. Ask the nearest object for what you need, or pass the part that the function needs as an argument.

### Composition over inheritance

- Prefer a small `abstract interface class` with one or two members to a base class with hooks to override.
- Give a class what it needs through its constructor, and combine small objects instead of extending a large one.
- Mark a class `final`, `base` or `interface` to say how it may be used. A new class that is not made to be extended is `final`. Adding `final` to a class that is already public is a breaking change.

### Small files and classes

- One main public type for each file, with its private helpers. The name of the file is the name of the type in `snake_case`, without the `qr_` prefix.
- A file of more than about 300 lines, or a class with more than about ten public members, is a sign to split. As with the 20-line ceiling, this is a soft rule, and `task style` only warns.

## Shared code

The encoder and the decoder are two sides of one format, so they share what must agree: the tables in `info.dart`, the arithmetic in `gf.dart` and the zigzag in `painter.dart`.

**Share** code when:

- **It must agree.** Two places that must give the same answer share one implementation, even if there are only two copies. Two copies drift.
- **It is the same knowledge,** with the same reason to change. For a small helper with no rule to agree on, wait for the third copy.
- **It is stable.** Code that still changes stays where it is until it settles.

**Don't share** when:

- **The likeness is an accident.** Code that looks the same but changes for different reasons stays apart.
- **The shared form needs options for each caller.** A flag or a callback that only one caller uses is a sign that the code is not shared. Split it back.

Share types and small pure functions. Keep shared code in `lib/src`, and export it from `lib/pure_qr.dart` only if an app needs it.

Tests can repeat themselves. A test that reads well on its own beats a shared helper that hides what it checks (DAMP, not DRY). Share the setup, not the assertions.

## Comments

- A comment says **why**, not what. If a comment explains what the code does, rename or extract until it doesn't need to.
- Don't leave code in comments, and don't leave notes about how the code was written. Git keeps the history.
- Every public API has a `///` doc comment: what it does, what it returns, and how it fails. The lint `public_member_api_docs` enforces this.
- Comments are in ASD-STE100; see [AGENTS.md](AGENTS.md#code-comments-asd-ste100).

## Tests

- **One behaviour for each test.** The name of the test is a sentence about that behaviour: `'decodeMulti skips a code that it cannot decode'`.
- **Arrange, act, assert,** in that order, each part once. Put a blank line between the parts when the test is longer than a few lines.
- **The 20-line ceiling applies.** Move the setup to a helper or a `setUp`.
- **Test through the public API** where possible. A round trip (`encodeQR`, then `QrDecoder.decode`) needs no fixture.
- **A round trip is not enough** for a change of the encoding: the encoder and the decoder can have the same mistake. Compare with a known bitmap or a vector also.
- **No logic in a test:** no loop or `if` that decides what to check. Use a table of cases with one `test` for each case instead.
- **A bug fix comes with a test** that fails without the fix.
