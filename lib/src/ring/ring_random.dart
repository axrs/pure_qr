/// Returns the next value of a sequence of pseudorandom 32-bit values.
///
/// This is the generator `xorshift32`. Each step stays in 32 bits, so JavaScript gives the same sequence. Do not start
/// with 0, because all the next values are then 0.
int nextRandom(int value) {
  final first = value ^ ((value << 13) & 0xFFFFFFFF);
  final second = first ^ (first >> 17);
  return second ^ ((second << 5) & 0xFFFFFFFF);
}
