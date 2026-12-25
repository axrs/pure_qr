import 'dart:convert';
import 'dart:typed_data';

import 'package:pure_codes/src/ring/text_primer.dart';

/// The number of bits of a probability. A probability is from 1 to 4095, for a bit that is 1.
const kProbabilityBits = 12;

/// The number of contexts: the last 0, 1, 2, 3 and 4 bytes, and the current word.
const _contexts = 6;

/// The number of counters of each context. The index is a hash of the context and the bits of the current byte.
const _counters = 1 << 16;

/// The start value of each weight, where 65536 is 1.
const _startWeight = 24000;

/// The speed at which the weights change. A test with short texts selected this value.
const _learningRate = 2;

/// The counters adapt to a new bit with the part `1 / (n + 1.6)`, where `n` is the number of bits before it.
///
/// A counter does not become slower after this number of bits, so that it can follow a change in the text.
const _maxCount = 30;

/// Predicts the next bit of a text from the bytes before it.
///
/// The encoder and the decoder have the same model, so the decoder knows each prediction of the encoder. The model mixes
/// the predictions of 6 contexts, as the compressor `lpaq` does. It uses only integers, thus each platform gives the same
/// result.
///
/// Before the first byte, the model reads [kTextPrimer]. Thus it knows URLs and frequent words, also for a short text.
final class TextModel {
  /// Creates a model that already read the primer.
  factory TextModel() => ._copy(_primed ??= TextModel._()..learn(utf8.encode(kTextPrimer)));

  TextModel._()
    : _probabilities = Uint16List(_contexts * _counters)..fillRange(0, _contexts * _counters, 1 << 15),
      _counts = Uint8List(_contexts * _counters),
      _weights = Int32List(_contexts)..fillRange(0, _contexts, _startWeight),
      _state = Uint32List(4)..[_partial] = 1;

  TextModel._copy(TextModel other)
    : _probabilities = .fromList(other._probabilities),
      _counts = .fromList(other._counts),
      _weights = .fromList(other._weights),
      _state = .fromList(other._state) {
    _hashContexts();
  }

  static TextModel? _primed;

  final Uint16List _probabilities;
  final Uint8List _counts;
  final Int32List _weights;

  /// The hash of each context, for the current byte.
  final Uint32List _hashes = Uint32List(_contexts);

  /// The counter of each context, for the next bit.
  final Uint32List _selected = Uint32List(_contexts);

  /// The prediction of each context for the next bit, on the scale of [_stretch].
  final Int32List _inputs = Int32List(_contexts);

  /// The values that change with each bit. The constants below are their positions in the list.
  final Uint32List _state;

  /// The position of the last 4 bytes. The newest byte is the lowest.
  static const _history = 0;

  /// The position of a hash of the letters after the last character that is not a letter.
  static const _word = 1;

  /// The position of the bits of the current byte, with a 1 before them.
  static const _partial = 2;

  /// The position of the last result of [predict].
  static const _prediction = 3;

  /// Returns the probability that the next bit is 1, from 1 to 4095.
  int predict() {
    var sum = 0;
    final partial = _state[_partial];
    for (var i = 0; i < _contexts; i++) {
      final index = i * _counters + ((_hashes[i] + partial * 0x9E35) & (_counters - 1));
      _selected[i] = index;
      final input = _stretch(_probabilities[index] >> 4);
      _inputs[i] = input;
      sum += input * _weights[i];
    }
    // Do not use a shift here. A shift of a negative number gives a different result in JavaScript.
    return _state[_prediction] = _squash(sum ~/ 65536);
  }

  /// Tells the model that the next bit is [bit]. Call [predict] before each call.
  void update(int bit) {
    final error = ((bit << kProbabilityBits) - _state[_prediction]) * _learningRate;
    final target = bit * 65535;
    for (var i = 0; i < _contexts; i++) {
      _weights[i] += (_inputs[i] * error) ~/ 1024;
      final index = _selected[i];
      final count = _counts[index];
      _probabilities[index] += (target - _probabilities[index]) * 10 ~/ (count * 10 + 16);
      if (count < _maxCount) _counts[index] = count + 1;
    }
    _state[_partial] = _state[_partial] << 1 | bit;
    if (_state[_partial] >= 256) _endByte();
  }

  /// Reads all the bits of [bytes].
  void learn(List<int> bytes) {
    for (final byte in bytes) {
      for (var shift = 7; shift >= 0; shift--) {
        predict();
        update((byte >> shift) & 1);
      }
    }
  }

  void _endByte() {
    final byte = _state[_partial] & 0xFF;
    _state[_partial] = 1;
    _state[_history] = (_state[_history] << 8 | byte) & 0xFFFFFFFF;
    _state[_word] = _isLetter(byte) ? (_state[_word] + (byte | 0x20) + 1) * 0x2F0B & 0xFFFFFF : 0;
    _hashContexts();
  }

  void _hashContexts() {
    _hashes[0] = 0;
    for (var bytes = 1, mask = 0xFF; bytes <= 4; bytes++, mask = mask << 8 | 0xFF) {
      _hashes[bytes] = _mix(_state[_history] & mask);
    }
    _hashes[5] = _mix(_state[_word]);
  }
}

bool _isLetter(int byte) => (byte | 0x20) >= 0x61 && (byte | 0x20) <= 0x7A || byte >= 0x80;

/// Returns a hash of 16 bits of [value]. Each product is less than 2^53, so it is exact in JavaScript also.
int _mix(int value) {
  final high = (value >> 16) * 0x6F4F;
  final low = (value & 0xFFFF) * 0x3D4D;
  final sum = (high + low + 0x1F35) & 0xFFFFFFFF;
  return (sum ^ (sum >> 15)) & 0xFFFF;
}

/// The values of the logistic function `4096 / (1 + e^-x)`, for each half from -8 to 8. They come from `lpaq`.
const _logistic = [
  1, 2, 3, 6, 10, 16, 27, 45, 73, 120, 194, 310, 488, 747, 1101, 1546, 2047, //
  2549, 2994, 3348, 3607, 3785, 3901, 3975, 4022, 4050, 4068, 4079, 4085, 4089, 4092, 4093, 4094,
];

/// Returns the probability of 12 bits for [value], where 256 is 1 on the logistic scale.
int _squash(int value) {
  if (value > 2047) return 4095;
  if (value < -2047) return 1;
  final shifted = value + 2048;
  final step = shifted & 127;
  final index = shifted >> 7;
  return (_logistic[index] * (128 - step) + _logistic[index + 1] * step + 64) >> 7;
}

/// The inverse of [_squash], for each probability.
final Int16List _stretched = _createStretched();

int _stretch(int probability) => _stretched[probability];

Int16List _createStretched() {
  final table = Int16List(1 << kProbabilityBits);
  var next = 0;
  for (var value = -2047; value <= 2047; value++) {
    for (final end = _squash(value); next <= end; next++) {
      table[next] = value;
    }
  }
  return table..fillRange(next, table.length, 2047);
}
