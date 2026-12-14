import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Extracts EXIF (software/comment/description/attribution tags, without
/// gating on camera make/model), XMP, C2PA/JUMBF, PNG text chunks, JPEG APP/COM,
/// WebP metadata chunks, and HEIC/AVIF metadata boxes directly from raw bytes.
class Step8PhotoMetadataReader {
  Step8PhotoMetadataReader._();

  // EXIF tags describing software, comments, descriptions, or provenance.
  // Camera Make (0x010F) and Model (0x0110) are intentionally excluded.
  static const List<int> _exifDescriptiveTags = [
    0x000B, // ProcessingSoftware
    0x010D, // DocumentName
    0x010E, // ImageDescription
    0x0131, // Software
    0x013B, // Artist
    0x013C, // HostComputer
    0x8298, // Copyright
    0x9286, // UserComment
    0x9C9B, // XPTitle
    0x9C9C, // XPComment
    0x9C9D, // XPAuthor
    0x9C9E, // XPKeywords
    0x9C9F, // XPSubject
    0xA430, // CameraOwnerName
  ];

  static bool isSvgOrGifHeader(Uint8List bytes) {
    if (bytes.length < 6) return false;
    final headLen = math.min(96, bytes.length);
    final head = utf8
        .decode(bytes.sublist(0, headLen), allowMalformed: true)
        .trimLeft()
        .toLowerCase();
    return head.startsWith('<svg') ||
        (head.startsWith('<?xml') && head.contains('<svg')) ||
        head.startsWith('gif87a') ||
        head.startsWith('gif89a');
  }

  /// Extracts container metadata segments and non-camera EXIF tag strings.
  static ({String containerText, String exifText}) extractAll(Uint8List bytes) {
    final containerOut = <String>[];
    final exifOut = <String>[];

    if (_isPng(bytes)) {
      _extractPngMetadata(bytes, containerOut, exifOut);
    } else if (_isJpeg(bytes)) {
      _extractJpegMetadata(bytes, containerOut);
      _collectExifTagStrings(img.decodeJpgExif(bytes), exifOut);
    } else if (_isWebp(bytes)) {
      _extractWebpMetadata(bytes, containerOut, exifOut);
    } else if (_isIsobmff(bytes)) {
      _extractIsobmffMetadata(bytes, containerOut);
    }

    return (
      containerText: containerOut.join('\n'),
      exifText: exifOut.join('\n'),
    );
  }

  static void _collectExifTagStrings(img.ExifData? exif, List<String> out) {
    if (exif == null || exif.isEmpty) return;
    _collectFromIfdContainer(exif, out);
  }

  static void _collectFromIfdContainer(
    img.IfdContainer container,
    List<String> out,
  ) {
    final descriptiveSet = _exifDescriptiveTags.toSet();
    for (final dir in container.directories.values) {
      for (final entry in dir.data.entries) {
        // Ignore camera hardware Make (0x010F) and Model (0x0110).
        if (entry.key == 0x010F || entry.key == 0x0110) continue;
        if (descriptiveSet.contains(entry.key) ||
            entry.value.type == img.IfdValueType.ascii) {
          final text = _decodeExifValueText(entry.key, entry.value);
          if (text.isNotEmpty) out.add(text);
        }
      }
      if (!dir.sub.isEmpty) {
        _collectFromIfdContainer(dir.sub, out);
      }
    }
  }

  static String _decodeExifValueText(int tag, img.IfdValue value) {
    if (value.type == img.IfdValueType.ascii) {
      return value.toString().trim();
    }
    final raw = value.toData();
    if (raw.isEmpty) return value.toString().trim();
    final extracted = <String>[];
    // Strip standard 8-byte EXIF UserComment encoding prefix if present.
    int start = 0;
    if (tag == 0x9286 && raw.length >= 8) {
      final prefix = ascii
          .decode(raw.sublist(0, 8), allowInvalid: true)
          .toUpperCase();
      if (prefix.startsWith('ASCII') ||
          prefix.startsWith('UNICODE') ||
          prefix.startsWith('JIS')) {
        start = 8;
      }
    }
    _extractReadableStrings(raw, start, raw.length, extracted);
    if (extracted.isNotEmpty) return extracted.join(' ');
    return value.toString().trim();
  }

  static void _extractExifFromTiffSlice(
    Uint8List slice,
    List<String> exifOut,
  ) {
    try {
      int start = 0;
      if (slice.length >= 6 &&
          slice[0] == 0x45 &&
          slice[1] == 0x78 &&
          slice[2] == 0x69 &&
          slice[3] == 0x66 &&
          slice[4] == 0x00 &&
          slice[5] == 0x00) {
        start = 6;
      }
      final tiffBytes = start == 0 ? slice : slice.sublist(start);
      final exif = img.ExifData.fromInputBuffer(img.InputBuffer(tiffBytes));
      _collectExifTagStrings(exif, exifOut);
    } catch (_) {}
  }

  static bool _isPng(Uint8List b) =>
      b.length >= 8 &&
      b[0] == 137 &&
      b[1] == 80 &&
      b[2] == 78 &&
      b[3] == 71 &&
      b[4] == 13 &&
      b[5] == 10 &&
      b[6] == 26 &&
      b[7] == 10;

  static bool _isJpeg(Uint8List b) =>
      b.length >= 4 && b[0] == 0xFF && b[1] == 0xD8;

  static bool _isWebp(Uint8List b) =>
      b.length >= 16 &&
      b[0] == 0x52 &&
      b[1] == 0x49 &&
      b[2] == 0x46 &&
      b[3] == 0x46 &&
      b[8] == 0x57 &&
      b[9] == 0x45 &&
      b[10] == 0x42 &&
      b[11] == 0x50;

  static bool _isIsobmff(Uint8List b) =>
      b.length >= 12 &&
      b[4] == 0x66 &&
      b[5] == 0x74 &&
      b[6] == 0x79 &&
      b[7] == 0x70;

  static void _extractPngMetadata(
    Uint8List bytes,
    List<String> containerOut,
    List<String> exifOut,
  ) {
    int offset = 8;
    while (offset + 12 <= bytes.length) {
      final length = (bytes[offset] << 24) |
          (bytes[offset + 1] << 16) |
          (bytes[offset + 2] << 8) |
          bytes[offset + 3];
      if (length < 0 || offset + 12 + length > bytes.length) break;

      final type = String.fromCharCodes(bytes, offset + 4, offset + 8);
      final dataStart = offset + 8;
      final dataEnd = dataStart + length;

      if (type == 'tEXt') {
        final slice = bytes.sublist(dataStart, dataEnd);
        containerOut.add(
          utf8.decode(slice, allowMalformed: true).replaceAll('\x00', ': '),
        );
      } else if (type == 'iTXt') {
        final parsed = _decodePngITxt(bytes, dataStart, dataEnd);
        if (parsed.isNotEmpty) containerOut.add(parsed);
      } else if (type == 'zTXt') {
        final parsed = _decodePngZTxt(bytes, dataStart, dataEnd);
        if (parsed.isNotEmpty) containerOut.add(parsed);
      } else if (type == 'eXIf') {
        _extractExifFromTiffSlice(bytes.sublist(dataStart, dataEnd), exifOut);
        _extractReadableStrings(bytes, dataStart, dataEnd, containerOut);
      } else if (type == 'caBX' || type == 'c2pa' || type == 'jUMb') {
        _extractReadableStrings(bytes, dataStart, dataEnd, containerOut);
      }

      offset = dataEnd + 4;
      if (type == 'IEND') break;
    }
  }

  static String _decodePngITxt(Uint8List bytes, int start, int end) {
    final nul1 = _indexOfByte(bytes, 0, start, end);
    if (nul1 < 0 || nul1 + 3 > end) {
      return utf8.decode(bytes.sublist(start, end), allowMalformed: true);
    }
    final keyword = utf8.decode(bytes.sublist(start, nul1), allowMalformed: true);
    final compFlag = bytes[nul1 + 1];
    final nul2 = _indexOfByte(bytes, 0, nul1 + 3, end);
    if (nul2 < 0) return keyword;
    final nul3 = _indexOfByte(bytes, 0, nul2 + 1, end);
    if (nul3 < 0 || nul3 + 1 > end) return keyword;

    final payload = bytes.sublist(nul3 + 1, end);
    if (compFlag == 0) {
      return '$keyword: ${utf8.decode(payload, allowMalformed: true)}';
    }
    if (!kIsWeb) {
      try {
        final inflated = zlib.decode(payload);
        return '$keyword: ${utf8.decode(inflated, allowMalformed: true)}';
      } catch (_) {}
    }
    return keyword;
  }

  static String _decodePngZTxt(Uint8List bytes, int start, int end) {
    final nul = _indexOfByte(bytes, 0, start, end);
    if (nul < 0 || nul + 2 > end) return '';
    final keyword = utf8.decode(bytes.sublist(start, nul), allowMalformed: true);
    if (!kIsWeb) {
      try {
        final inflated = zlib.decode(bytes.sublist(nul + 2, end));
        return '$keyword: ${utf8.decode(inflated, allowMalformed: true)}';
      } catch (_) {}
    }
    return keyword;
  }

  static void _extractJpegMetadata(Uint8List bytes, List<String> out) {
    int offset = 2;
    while (offset + 4 <= bytes.length) {
      if (bytes[offset] != 0xFF) break;
      while (offset < bytes.length && bytes[offset] == 0xFF) {
        offset++;
      }
      if (offset >= bytes.length) break;
      final marker = bytes[offset++];
      if (marker == 0xD9 || marker == 0xDA) break; // EOI or SOS
      if (marker == 0x00 ||
          marker == 0x01 ||
          (marker >= 0xD0 && marker <= 0xD7)) {
        continue;
      }
      if (offset + 2 > bytes.length) break;
      final segLen = (bytes[offset] << 8) | bytes[offset + 1];
      if (segLen < 2 || offset + segLen > bytes.length) break;
      final payloadStart = offset + 2;
      final payloadEnd = offset + segLen;

      if (marker == 0xFE || (marker >= 0xE1 && marker <= 0xEF)) {
        _extractReadableStrings(bytes, payloadStart, payloadEnd, out);
      }
      offset = payloadEnd;
    }
  }

  static void _extractWebpMetadata(
    Uint8List bytes,
    List<String> containerOut,
    List<String> exifOut,
  ) {
    int offset = 12;
    while (offset + 8 <= bytes.length) {
      final fourCc = String.fromCharCodes(bytes, offset, offset + 4);
      final chunkSize = bytes[offset + 4] |
          (bytes[offset + 5] << 8) |
          (bytes[offset + 6] << 16) |
          (bytes[offset + 7] << 24);
      if (chunkSize < 0 || offset + 8 + chunkSize > bytes.length) break;
      final dataStart = offset + 8;
      final dataEnd = dataStart + chunkSize;
      if (fourCc == 'EXIF') {
        _extractExifFromTiffSlice(bytes.sublist(dataStart, dataEnd), exifOut);
        _extractReadableStrings(bytes, dataStart, dataEnd, containerOut);
      } else if (fourCc == 'XMP ' || fourCc == 'C2PA' || fourCc == 'JUMB') {
        _extractReadableStrings(bytes, dataStart, dataEnd, containerOut);
      }
      offset += 8 + chunkSize + (chunkSize.isOdd ? 1 : 0);
    }
  }

  static void _extractIsobmffMetadata(Uint8List bytes, List<String> out) {
    int offset = 0;
    while (offset + 8 <= bytes.length) {
      int size = (bytes[offset] << 24) |
          (bytes[offset + 1] << 16) |
          (bytes[offset + 2] << 8) |
          bytes[offset + 3];
      final type = String.fromCharCodes(bytes, offset + 4, offset + 8);
      int headerSize = 8;
      if (size == 1) {
        if (offset + 16 > bytes.length) break;
        size = (bytes[offset + 8] << 24) |
            (bytes[offset + 9] << 16) |
            (bytes[offset + 10] << 8) |
            bytes[offset + 11];
        if (bytes[offset + 8] != 0 || size < 16) break;
        headerSize = 16;
      } else if (size == 0) {
        size = bytes.length - offset;
      }
      if (size < headerSize || offset + size > bytes.length) break;
      if (type != 'mdat' && type != 'ftyp') {
        _extractReadableStrings(bytes, offset + headerSize, offset + size, out);
      }
      offset += size;
    }
  }

  static int _indexOfByte(Uint8List bytes, int target, int start, int end) {
    for (int i = start; i < end; i++) {
      if (bytes[i] == target) return i;
    }
    return -1;
  }

  static void _extractReadableStrings(
    Uint8List bytes,
    int start,
    int end,
    List<String> out,
  ) {
    final asciiBuf = StringBuffer();
    for (int i = start; i < end; i++) {
      final b = bytes[i];
      if ((b >= 0x20 && b <= 0x7E) || b == 0x0A || b == 0x0D || b == 0x09) {
        asciiBuf.writeCharCode(b);
      } else {
        if (asciiBuf.length >= 4) out.add(asciiBuf.toString());
        asciiBuf.clear();
      }
    }
    if (asciiBuf.length >= 4) out.add(asciiBuf.toString());

    // Capture UTF-16LE and UTF-16BE ASCII runs (EXIF XPComment / UserComment).
    _extractUtf16Strings(bytes, start, end, littleEndian: true, out: out);
    _extractUtf16Strings(bytes, start, end, littleEndian: false, out: out);
  }

  static void _extractUtf16Strings(
    Uint8List bytes,
    int start,
    int end, {
    required bool littleEndian,
    required List<String> out,
  }) {
    final buf = StringBuffer();
    int i = start;
    while (i + 1 < end) {
      final charByte = littleEndian ? bytes[i] : bytes[i + 1];
      final zeroByte = littleEndian ? bytes[i + 1] : bytes[i];
      if (zeroByte == 0 && charByte >= 0x20 && charByte <= 0x7E) {
        buf.writeCharCode(charByte);
        i += 2;
      } else {
        if (buf.length >= 4) out.add(buf.toString());
        buf.clear();
        i += 1;
      }
    }
    if (buf.length >= 4) out.add(buf.toString());
  }
}
