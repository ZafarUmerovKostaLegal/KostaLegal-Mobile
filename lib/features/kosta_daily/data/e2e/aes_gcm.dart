import 'dart:typed_data';

import 'package:pointycastle/export.dart';

const _block = 16;
const _reduction = [
  0x0000,
  0x1c20,
  0x3840,
  0x2460,
  0x7080,
  0x6ca0,
  0x48c0,
  0x54e0,
  0xe100,
  0xfd20,
  0xd940,
  0xc560,
  0x9180,
  0x8da0,
  0xa9c0,
  0xb5e0,
];

class AesGcm {
  AesGcm(Uint8List key) {
    _aes.init(true, KeyParameter(key));
    final hash = Uint8List(_block);
    _aes.processBlock(Uint8List(_block), 0, hash, 0);
    final view = ByteData.sublistView(hash);
    var high = view.getInt64(0);
    var low = view.getInt64(8);
    _high[8] = high;
    _low[8] = low;
    for (var i = 4; i > 0; i >>= 1) {
      final carry = (low & 1) == 0 ? 0 : 0xe1 << 56;
      low = (high << 63) | (low >>> 1);
      high = (high >>> 1) ^ carry;
      _high[i] = high;
      _low[i] = low;
    }
    for (var i = 2; i <= 8; i *= 2) {
      for (var j = 1; j < i; j++) {
        _high[i + j] = _high[i] ^ _high[j];
        _low[i + j] = _low[i] ^ _low[j];
      }
    }
  }

  static const tagLength = 16;

  final _aes = AESEngine();
  final _high = Int64List(16);
  final _low = Int64List(16);

  Uint8List seal(Uint8List iv, Uint8List data, Uint8List extra) {
    final out = Uint8List(data.length + tagLength);
    _stream(iv, data, data.length, out);
    out.setRange(data.length, out.length, _tag(iv, out, data.length, extra));
    return out;
  }

  Uint8List? open(Uint8List iv, Uint8List sealed, Uint8List extra) {
    final length = sealed.length - tagLength;
    if (length < 0) return null;
    final tag = _tag(iv, sealed, length, extra);
    var difference = 0;
    for (var i = 0; i < tagLength; i++) {
      difference |= tag[i] ^ sealed[length + i];
    }
    if (difference != 0) return null;
    final out = Uint8List(length);
    _stream(iv, sealed, length, out);
    return out;
  }

  Uint8List _counter(Uint8List iv) => Uint8List(_block)..setRange(0, 12, iv);

  void _stream(Uint8List iv, Uint8List data, int length, Uint8List out) {
    final counter = _counter(iv);
    final view = ByteData.sublistView(counter);
    final mask = Uint8List(_block);
    var number = 2;
    for (var offset = 0; offset < length; offset += _block) {
      view.setUint32(12, number++);
      _aes.processBlock(counter, 0, mask, 0);
      final size = length - offset < _block ? length - offset : _block;
      for (var i = 0; i < size; i++) {
        out[offset + i] = data[offset + i] ^ mask[i];
      }
    }
  }

  Uint8List _tag(Uint8List iv, Uint8List data, int length, Uint8List extra) {
    var high = 0;
    var low = 0;

    void mix(int a, int b) {
      final x = high ^ a;
      final y = low ^ b;
      var zh = 0;
      var zl = 0;
      for (var half = 0; half < 2; half++) {
        final word = half == 0 ? y : x;
        for (var shift = 0; shift < 64; shift += 4) {
          if (half != 0 || shift != 0) {
            final rest = zl & 15;
            zl = (zh << 60) | (zl >>> 4);
            zh = (zh >>> 4) ^ (_reduction[rest] << 48);
          }
          final nibble = (word >>> shift) & 15;
          zh ^= _high[nibble];
          zl ^= _low[nibble];
        }
      }
      high = zh;
      low = zl;
    }

    void absorb(Uint8List bytes, int size) {
      final view = ByteData.sublistView(bytes);
      final whole = size - size % _block;
      for (var i = 0; i < whole; i += _block) {
        mix(view.getInt64(i), view.getInt64(i + 8));
      }
      if (whole == size) return;
      final last = Uint8List(_block)..setRange(0, size - whole, bytes, whole);
      final tail = ByteData.sublistView(last);
      mix(tail.getInt64(0), tail.getInt64(8));
    }

    absorb(extra, extra.length);
    absorb(data, length);
    mix(extra.length * 8, length * 8);

    final counter = _counter(iv)..[15] = 1;
    final out = Uint8List(_block);
    _aes.processBlock(counter, 0, out, 0);
    final view = ByteData.sublistView(out);
    view
      ..setInt64(0, view.getInt64(0) ^ high)
      ..setInt64(8, view.getInt64(8) ^ low);
    return out;
  }
}
