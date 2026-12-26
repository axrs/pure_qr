# Agent guidelines

Guidance for AI coding agents (and humans) working in this repository. Read this before changing anything.

## What this is

pure_qr is a Dart package that generates QR codes and reads them from raw pixels. It has **no runtime dependencies** and no native code.

The goal is to read as many of the QR codes in a frame as possible, as a commercial batch scanner does, but only for QR codes. `task benchmark:detection` measures this with photos. A change to the decoder must not read fewer codes there. If it reads more codes but needs more time, report the two numbers. [README.md](README.md) describes the public API.

| Path | What it has |
|---|---|
| `lib/pure_qr.dart` | The exports: the public API |
| `lib/src/encode_qr.dart`, `opts.dart`, `codec.dart`, `symbol.dart` | `encodeQR`, its options, `QrCodec`, which a test can replace, and `QrSymbol`, the encoded code with the role of each module |
| `lib/src/style.dart`, `drawing.dart`, `svg.dart`, `raster.dart`, `png.dart`, `style_check.dart`, `style_presets.dart`, `logo.dart`, `emblem.dart`, `emblem_layer.dart`, `christmas_*.dart`, `easter_*.dart`, `halloween_*.dart`, `picture.dart`, `shapes.dart`, `module_shapes.dart`, `finder_shapes.dart`, `themed_shapes.dart`, `shape_parts.dart`, `shape_pen.dart`, `shape_paths.dart`, `module_cells.dart`, `image_colors.dart` | `QrStyle`, a styled code as layers of paths, its SVG text, RGBA pixels and PNG file, the check that it can be scanned, the ready-made styles, the logo, the ready-made pictures for it, the styles for the holidays, the picture, the shapes of the modules and of the finder patterns, the shapes with more than one color, the parts and the pen that draw them, the geometry of the shapes, the dark modules that a shape fills, and the colors of image pixels |
| `lib/src/qr_payload.dart` | `QrPayload`: the text of Wi-Fi, message, call, email, map, contact and event codes |
| `lib/src/encoder.dart`, `segment.dart`, `painter.dart`, `penalty.dart` | Text to code words, code words to modules, and the score of a mask |
| `lib/src/template.dart`, `code_layout.dart`, `masks.dart` | The function patterns, the order of the data modules, and the masks, for the encoder and the decoder |
| `lib/src/decoder.dart`, `video_decoder.dart`, `image_decoder.dart` | `QrDecoder` for images, `QrVideoDecoder` for the frames of a video, and the outline of a decode, which they share. The next rows are its steps, in order |
| `lib/src/frame_scanner.dart`, `variants.dart`, `pyramid.dart`, `tone.dart`, `enlarger.dart`, `trio_search.dart`, `finder_check.dart`, `contrast_map.dart`, `timing_check.dart`, `corner_estimator.dart`, `video_tiles.dart` | The search of `decodeMulti` for all the codes, in smaller, negative and smooth forms of the image |
| `lib/src/bent_sampler.dart`, `bent_grid.dart`, `grid_fitter.dart`, `equalizer.dart`, `known_modules.dart`, `pair_search.dart` | The slow passes of `decodeMulti`: codes on paper that is not flat, codes that are not sharp, and codes with only two finder patterns |
| `lib/src/code_reader.dart` | The modules of one code to a result |
| `lib/src/binarizer.dart`, `brightness.dart`, `measured_image.dart`, `block_grid.dart`, `block_measurer.dart`, `threshold.dart`, `despeckle.dart` | Pixels to a black and white `Bitmap` |
| `lib/src/detector.dart`, `finder.dart`, `finder_scanner.dart`, `run_scanner.dart`, `alignment.dart`, `alignment_grid.dart`, `module_size.dart`, `perspective.dart` | A `Bitmap` to the modules of a code |
| `lib/src/format_info.dart`, `code_words.dart`, `payload.dart` | Modules to text |
| `lib/src/compact/` | Micro QR and rMQR: `encodeMicroQr`, `encodeRmqr` and `CompactQrDecoder`. `QrDecoder` does not use it |
| `lib/src/code_frame.dart`, `result_image_extractor.dart` | The position of the code and the optional image of the result |
| `lib/src/image.dart`, `image_check.dart`, `pattern.dart`, `bounds.dart`, `decode_options.dart`, `decode_result.dart`, `result_image.dart`, `decoder_state.dart` | The types of the input, the options, the result and the buffers |
| `lib/src/bitmap.dart`, `transpose.dart`, `gf.dart`, `gf_tables.dart`, `rs.dart`, `info.dart` | The packed bitmap, Galois field and Reed-Solomon arithmetic, and the tables of the QR standard |
| `lib/src/worker.dart`, `worker_isolate.dart`, `worker_messages.dart` | `QrWorker`, which decodes in a background isolate |
| `benchmark/` | The benchmarks of the encoder and the decoder |
| `tool/` | The scripts of the checks, and the script that draws the images of the README in `doc/images`, with their tests in `test/tool/` |
| `example/` | A Flutter app for Android that reads codes from the camera. It has its own `pubspec.yaml` and tests |
| `pure_codes/` | The package pure_codes: the codes that are not QR codes: the barcodes, the Aztec code, the Data Matrix, the MaxiCode, the PDF417, the ArUco markers, the AprilTags and the Ring Code. It has its own `pubspec.yaml`, tests and [documents](pure_codes/README.md) |
| `site/` | A web page that makes styled QR codes and the codes of pure_codes, reads codes with the camera, and offers the APK of the example app, in pure Dart with `package:web`. It has its own `pubspec.yaml` and tests |
| `test/vectors/`, `yomu/` | Git submodules with test fixtures. They belong to other projects |

The package started as a port of [Paul Miller's qr](https://github.com/paulmillr/qr) (generation and core decoding) and [Yomu](https://github.com/rebaz94/yomu) (detection). When behaviour is unclear, compare with them and with the QR standard, ISO/IEC 18004.

## How to work

1. **Read first.** Read the code that you change, its tests, and [GUIDELINES.md](GUIDELINES.md).
2. **One concern for each change.** Keep it to roughly 400 changed lines or fewer, excluding fixtures and generated files. Include its tests. Don't mix a refactor with a change of behaviour.
3. **Verify.** Run the checks below. Report failures as they are; don't skip or weaken a test to get green.
4. **Stop at the commit point.** Don't commit, push, tag or start the next change. Summarise what changed, list the files, propose a commit message, and wait for the user to review.

Ask instead of guessing when the request is ambiguous.

## Checks

Use the tool versions of `.tool-versions`, and [task](https://taskfile.dev/installation) to run the checks of `Taskfile.yml`:

```sh
task fixtures                        # get the submodules that the tests read; one time
task check                           # every check: format, analyze, imports, style, workflows and tests
task analysis                        # the checks with no tests, and the STE warnings
task test -- test/src/gf_test.dart   # the tests of one file
task coverage                        # the tests, with coverage/lcov.info
task benchmark:detection             # the codes that the decoder reads in photos; add "-- lots" for one category
task benchmark:many                  # the time of QrDecoder.decode on images with many codes
task benchmark:video                 # the time of QrDecoder.decode and QrVideoDecoder.decode on camera frames, for the README
task benchmark:barcode               # the barcodes and PDF417 codes that the decoders of pure_codes read in simulated photos
task benchmark:matrix                # the QR, Micro QR, rMQR, Ring, Aztec, Data Matrix and MaxiCode codes, ArUco markers and AprilTags that the decoders read in simulated photos with damage
task benchmark                       # the benchmarks; run nothing else at the same time
task benchmark:compare               # the comparison with the JavaScript qr, for the README
task images                          # draw the images of the styles in the README again, after a change to a style
task lint                            # DCM, only when the user asks for it; never on CI
task example                         # the format, analysis and tests of the example app; needs Flutter, never on CI
task codes                           # the checks and tests of the package pure_codes; CI runs it too
task site                            # the format, analysis, tests and build of the web page in site
task site:app                        # add the signed APK of the example app and its digests to site/build; see example/README.md
```

Run `task check` before you stop at a commit point, and also `task codes` if you change `pure_codes`, or a script in `tool` that it uses. CI calls the same tasks.

Without `task fixtures`, the fixture tests are skipped or not registered, and the tests of `QrWorker` fail with "Sample image not found". A run without the fixtures does not prove that decoding works, so say so when you report it.

Two checks have a baseline of known findings, from before the rules were added:

- `task style` compares with `tool/style_baseline.json`.
- `task lint` compares with `tool/dcm_baseline.json` and `tool/dcm_duplicates_baseline.json`. DCM needs a license, so it runs only on a local machine, when the user asks for it.

Fix a new finding; never add it to a baseline. When a change fixes known findings, run the task with `-- --update` in the same change, so that the baseline only gets smaller.

## Commit messages

Only five types are allowed: `feature`, `fix`, `chore`, `doc`, `test`. No `feat`, `docs`, `build`, `ci`, `perf`, `refactor` or `style`.

```
<type>[!]: <imperative summary, at most 72 characters>
```

A commit message has **no scope**: write `fix: …`, never `fix(decoder): …`. The message is one line, with no body and no trailers. `!` marks a breaking change.

## Versions and changelog

Follow [semver](https://semver.org). A `feature` or `fix` updates, in the same change:

- **`CHANGELOG.md`:** a heading for the new version at the top, with the message of each `feature` and `fix` commit, word for word.
- **`pubspec.yaml`:** `version:`.

| Change | Version |
|---|---|
| Breaking (`!`) | major |
| `feature` | minor |
| `fix` | patch |
| `chore`, `doc`, `test` | no change |

Each symbol that `lib/pure_qr.dart` exports is public API. Some exports have no `show` list (for example `codec`, `decoder` and `worker`), so each public name in those files is public API too. The low-level parts (`Gf`, `Rs`, `QrInfo`, the painter and the encoder steps) are not exported: a test imports them from `src`.

## Code rules

- **No runtime dependencies.** `pubspec.yaml` has no `dependencies`, and `lib` imports no other package, not even `package:meta`. `task imports` checks this.
- **The two packages are isolated.** `lib` of pure_qr and `lib` of `pure_codes` do not import each other. pure_qr has only QR codes; each other code goes in `pure_codes`. Only the tests and the benchmark of `pure_codes` use pure_qr, as a dev dependency. A version or a changelog entry belongs to one package.
- **No platform libraries.** `lib` does not import `dart:io`, `dart:ffi`, `dart:ui` or a web library. The input is raw pixels; loading an image is the work of the app. Only the files of the worker import `dart:isolate`.
- **No throwing.** `lib` has no `throw` and no `rethrow`; `task style` fails on one. A public operation that can fail returns a `QrResult`: a `QrSuccess`, or a `QrFailure` with a `QrFailureReason`. Wrong use by the caller is a failure too. Internal steps return `null` when they cannot continue. `QrDecoder.decode` returns an empty list when it finds no code, and skips a code that it cannot decode. See [GUIDELINES.md](GUIDELINES.md#errors).
- **State is optional and not shared.** `QrDecoderState` only reuses buffers: a decode with a state gives the same result as a decode without it. One state belongs to one isolate.
- **The worker mirrors the decoder.** `QrWorker` sends options and results between isolates as maps. When you add a field to `QrImage`, `QrDecodeOptions` or `QrDecodeResult`, add it to both functions for that type in `worker_messages.dart`, with a test.
- **Performance is a feature.** Measure a change to a hot path with `task benchmark` before and after, and report the two results. See [GUIDELINES.md](GUIDELINES.md#hot-paths).
- **Coverage.** New code comes with its tests. Do not let the number in the README go down.

## Code comments: ASD-STE100

Write every new or changed code comment in **ASD-STE100 Simplified Technical English** (STE). This applies to `///` doc comments, `//` comments, `TODO`s, and `#` comments in YAML and other configuration files. It doesn't apply to identifiers, string literals, commit messages or Markdown pages. Many older comments are not in STE: `task ste` warns about them and does not fail.

The rules that matter most:

- **Words.** Use words from the STE dictionary, with their approved meaning only. Use one word for one meaning, and always the same word for the same thing. Technical names are allowed: Dart and API identifiers (`Bitmap`, `QrDecoder.decode`) and the terms of the QR standard (`module`, `finder pattern`, `mask`, `code word`, `quiet zone`). Write identifiers in backticks.
- **Verbs.** Use the simple tenses only: imperative, infinitive, simple present, simple past and simple future. Use the past participle only as an adjective. Don't use `-ing` forms, except in technical names. Use the active voice; use the passive voice only in descriptions, and only when you must.
- **Sentences.** A sentence has one topic. A sentence that gives an instruction has a maximum of 20 words. A descriptive sentence has a maximum of 25 words. A paragraph has a maximum of six sentences.
- **Instructions.** Use the imperative. Give one instruction for each sentence. Put a condition before the instruction: "If the list is empty, return `null`."
- **Noun clusters.** Use a maximum of three nouns together. Split longer clusters with prepositions: "the size of the module grid", not "module grid size value".
- **Clarity.** Keep the articles (`a`, `an`, `the`). Don't use contractions, slang, idioms or phrasal verbs ("set up", "carry out", "find out"). Use a vertical list for three or more items in a sequence.
- **Warnings.** Start a warning with a clear instruction, then give the reason: "Do not share a state between isolates. The buffers are not safe for concurrent use."

```dart
// Not STE:
/// Basically just grabs the brightness, and if the image is too tiny we bail out.

// STE:
/// Reads the brightness of each pixel.
///
/// Returns `null` if the image is too small.
```

A doc comment must still give the information that the reader needs. If STE makes a sentence unclear, write two short sentences. Don't remove the information.

## Documents

A change of documented behaviour updates [README.md](README.md) in the same change, including its examples and its API table. Use numbers in the performance section only from a run of the benchmarks.

## Don'ts

- Don't commit, push, create branches or open pull requests unless the user asks.
- Don't add a runtime dependency. A new dev dependency needs the user's agreement.
- Don't edit the files of the submodules `yomu` and `test/vectors`, or move them to other commits.
