# Code guidelines

How code in pure_qr is shaped. [AGENTS.md](AGENTS.md) has the rules of the workflow; this page has the rules of the code.

The rules apply to new and changed code. Older code, above all `decoder.dart`, does not obey all of them, and `tool/style_baseline.json` lists what is known. Improve the code that you touch, but don't rewrite a file only for its style.

## Public functions are a list of named steps

A public function reads top to bottom as a short list of steps. Each step is a private function whose name says what it does. A reader learns what the function does from the public function alone, and reads a step only to learn how.

```dart
Bitmap encodeQR({required String text, QrOpts? opts}) {
  final options = opts ?? const QrOpts();
  final encoding = options.encoding ?? QrInfo.detectType(text);
  final (:version, :data) = _fitVersion(options, encoding, text);
  final code = drawQRBest(version: version, ecc: options.ecc, data: data, maskIdx: options.mask);
  return _applyLayout(options, code);
}
```

What to avoid is one public function that does everything inline: the loop over the versions, the border and the scale between the calls to the steps.

- **The public function is the outline.** Each line is one step, at one level of detail. Don't mix a call to a step with the inline details of another.
- **Name the step for what it does**, as a verb: `_fitVersion`, `_readInfoBits`, `_applyLayout`.
- **Use local variables with plain names.** Avoid deep nesting such as `step3(step2(step1(x)))`.
- **Steps are private** (`_name`) unless another library needs them. A step that is public for tests is a sign that it belongs in its own unit.
- **Keep the list short.** If a function has more than about seven steps, group some of them into a named step.

Small functions with no steps (a getter, a one-line mapping) stay as they are.

## Functions are small and do one thing

- **One thing.** A function reads, checks, decides, maps or writes; it does not do two of them. If you cannot name it without "and", split it. A flag argument that picks between two behaviours is two functions.
- **A ceiling of 20 lines.** Keep the body at 20 lines or fewer, as `dart format` writes it: count from the line after the opening `{` (or `=>`) to the line before the closing `}`, with blank lines and comments. `task style` checks this.
- **Split, don't squeeze.** When a body grows past the ceiling, extract named steps. Don't join lines, shorten names or drop comments to get under it.
- **Shallow.** One level of nesting is normal and two is the most. A nested loop over `y` and `x` counts as one level.
- **Where practical.** Some bodies are clearer whole: an exhaustive `switch` with one short line for each case, a table of constants, or a [hot path](#hot-paths). A test body follows the same ceiling; move the setup to a helper or a `setUp`.

## Prefer small pure functions

Where possible, a step is a small **pure** function: its result depends only on its arguments, and it changes nothing outside itself. Encoding and decoding need no clock, no I/O and no global state, so most steps can be pure.

- **Return, don't mutate.** Return a new value instead of changing an argument or a field. The exceptions are the buffers of `QrDecoderState` and the `Bitmap` that a function draws into; say so in the doc comment.
- **Static or top-level.** A pure step needs no `this`: make it a private top-level function or a `static` method, so that the reader sees that it reads no state.
- **Easy to test.** A pure function is tested with arguments and a result. If a private step has enough logic to need its own tests, move it to its own library and test it there.

## Hot paths

The loops over pixels, modules and code words run up to millions of times for one image. There, speed comes before the other rules of this page. A hot path may:

- have a body of more than 20 lines, when a split costs a call for each pixel;
- change a buffer in place, and reuse the buffers of `QrDecoderState`;
- use an index loop instead of `map`, `where` or a collection literal;
- read `Uint8List`, `Uint32List` and the packed words of `Bitmap` directly.

In return:

- **Measure.** Run `task benchmark` before and after, and keep the slower-to-read form only if it is faster. Don't guess.
- **Keep it local.** The public function around the hot path still reads as a list of steps.
- **Explain it.** A comment says why the code has this form.
- **Don't allocate in the loop.** Make lists, records and closures before the loop. Wrap a log message in the closure of `qrLog`, and don't call `qrLog` for each pixel.
- **Copy a list, don't make a view of it.** Use `sublist`, not `sublistView` or `view`. When a compiled program has a view of a `Uint8List` or a `Uint32List`, the compiler makes other reads of such lists slower: one view in the encoder made the decoder need 50% more time.
- **Mind the web.** In JavaScript, bitwise operators give 32-bit results and an `int` is exact only to 2^53. Keep words at 32 bits, and mask them with `0xFFFFFFFF`.

## Arguments

- **Public functions use named arguments**, as the API does now: `encodeQR(text: …)`, `get(x: …, y: …)`. The exception is the one value that the function is about: `QrDecoder.decode(image, state: …, options: …)`.
- **Name two values of the same type.** `x` and `y`, or `width` and `height`, are always named in the public API.
- **A maximum of three positional arguments**, also in private functions. `task style` checks this.
- **Private steps take the oldest argument first and the data last:** options, then state, then the image or the bits: `_fitVersion(options, encoding, text)`.
- **Optional arguments are named**, never positional (`[…]`). Mark a named argument `required` unless it has a sensible default.

## Errors

- **Wrong use by the caller** throws an `ArgumentError` with the name of the argument: a size of zero, a negative padding, a version outside 1 to 40.
- **Input that cannot be processed** throws an `Exception` with a message that tells what failed: a text that is too long, an image with no code.
- **Check early.** Check the arguments at the start of the public function, before any work.
- **Catch with a type:** `on Exception catch (_)`. An `Error` is a bug, so don't hide it. A decode step may catch an `Exception` to try the next strategy; say in a comment which failure it expects.
- **Document it.** The doc comment of a public function says what it throws and when.

## Types

### Make illegal states unrepresentable

Model a value so that a wrong combination cannot be built. Use an enum or a sealed class with one subtype for each case, and an exhaustive `switch` expression to read it, instead of nullable fields or a `bool` flag.

```dart
int bytesPerPixel(ImageFormat format) => switch (format) {
  .rgb => 3,
  .rgba => 4,
  .grayscale => 1,
};
```

Don't add a `default` or a `_` case to a `switch` over an enum: without it, the analyzer finds each `switch` that a new value breaks.

### Immutable by default

- Fields are `final`, and a class with only final fields has a `const` constructor. A mutable class, such as `Bitmap` or `QrDecoderState`, needs a reason.
- No setters. To change a value, return a new one.
- Locals are `final` unless they must change.

`QrImage` and `QrResultImage` hold the pixel buffer of the caller with no copy, because a copy of each video frame is expensive. Don't write to that buffer.

### Strive for no `dynamic`, no unchecked casts and no `!`

- **Prefer `Object?` to `dynamic`,** and narrow it with a pattern.
- **Prefer a pattern or a promoted local to `as` and `!`:** `if (scale case final factor? when factor > 1)`.
- **Keep them few and local.** The messages between the isolates in `worker.dart` are untyped maps. Read them in one private step, and give typed values to the rest of the code.

## Control flow

### Guard clauses and early return

Handle the failure and the special cases first, and return. The main path comes last, with no indentation. Don't write `else` after a `return`; `task style` checks this.

### Command–query separation

A function either answers a question or changes state; it does not do both. A `get…` or `is…` never writes.

### Expressions over accumulation

Outside a hot path, prefer an expression that builds the value at once to a variable that a loop fills: a `switch` expression, collection `if` and `for`, `map`, `where` and `fold`. A loop is fine when it is clearer, for example when it stops early or has more than one result.

## Names and constants

- Name a thing for what it means, not for its type: `moduleSize`, not `value`; `candidates`, not `list`.
- Write words in full. Abbreviations are only the ones of the QR standard and of common Dart use: `ecc`, `rs`, `gf`, `rgb`, `x`, `y`, `opts`.
- A boolean reads as a statement: `isInverted`, `hasBorder`.
- A function is a verb (`findFinder`), a value is a noun (`finder`), a converter starts with `to` (`toBitmap`).
- One word for one concept: a `module` is a cell of the QR code, and a `pixel` is a cell of the image. Don't mix them.
- **Use named constants.** Give a threshold or a limit a name and a comment that tells where it comes from: the QR standard, the project that the code was ported from, or a measurement. `0`, `1` and `-1` in an obvious use need no name.

## Objects and files

- **Talk to the nearest object.** Don't reach through other objects. Pass the part that the function needs.
- **Composition over inheritance.** Give a class what it needs through its constructor. A new class that is not made to be extended is `final`.
- **Small files and classes.** Aim for one main public type for each file, with its private helpers. A file of more than about 300 lines, or a class with more than about ten public members, is a sign to split. This is a soft rule, and `task style` only warns.

## Shared code

Share code when two places must give the same answer, or when a third copy appears: the encoder and the decoder read the same tables in `info.dart` and the same zigzag in `painter.dart`. Don't share code that only looks the same, or that needs a flag for each caller.

Tests can repeat themselves. A test that reads well on its own beats a shared helper that hides what it checks. Share the setup, not the assertions.

## Comments

- A comment says **why**, not what. If a comment explains what the code does, rename or extract until it doesn't need to.
- Don't leave code in comments, and don't leave notes about how the code was written. Git keeps the history.
- Every public API has a `///` doc comment: what it does, what it returns, and what it throws. The lint `public_member_api_docs` enforces this.
- Comments are in ASD-STE100; see [AGENTS.md](AGENTS.md#code-comments-asd-ste100).

## Tests

- **One behaviour for each test.** The name of the test is a sentence about that behaviour: `'decodeMulti skips a code that it cannot decode'`.
- **Arrange, act, assert,** in that order, each part once.
- **Test through the public API** where possible. A round trip (`encodeQR`, then `QrDecoder.decode`) needs no fixture.
- **A round trip is not enough** for a change of the encoding: the encoder and the decoder can have the same mistake. Compare with a known bitmap or a vector also.
- **No logic in a test:** no loop or `if` that decides what to check. Use a table of cases with one `test` for each case instead.
- **A bug fix comes with a test** that fails without the fix.
