import 'dart:io';

/// ZFC-017 coverage policy for generator-input `$` archetypes (zuraffa_core#94).
///
/// The 100% line-coverage gate measures the hand-written kernel's executable
/// lines. Zorphy generator-input declarations — the `$`-prefixed archetypes
/// the zorphy 3.0.3 emitter reads (`$Foo`, plus its `$FooLeaf` leaves) — are
/// build-time vocabulary: the generated public classes (`*.zorphy.dart`,
/// themselves excluded from the measurement) are what actually executes, and
/// the hand-written archetype bodies (const constructors, body factories)
/// never run in tests. Covering them would either widen the public surface
/// (AGENTS.md rule 2) or construct generator-input archetypes directly.
///
/// Policy: executable lines INSIDE a `$`-prefixed type declaration
/// (class / mixin / mixin class / enum / extension / extension type) under
/// `lib/` (excluding `*.g.dart` / `*.zorphy.dart` build artifacts) are exempt
/// from the measurement. The exemption is narrow and loud:
///   - only `$`-prefixed declarations qualify — every other uncovered line
///     still fails the gate;
///   - every exempted line is printed with its owning declaration, so an
///     exemption is never silent;
///   - an unreadable source or a malformed report is a hard error
///     (fail closed, never a silent green).
///
/// Usage:
///   dart run tool/exempt_generator_input.dart [--lcov <path>] [--root <dir>]
///
/// `--lcov` defaults to `coverage/lcov.info` (the gate's output path);
/// `--root` defaults to `<cwd>/lib`. The file is rewritten in place and the
/// rewrite is idempotent: a second run exempts nothing (the lines are already
/// gone). Limitations, by design: declarations must place their keyword and
/// name on one line, and string literals carrying nested string-literal
/// interpolation are not modeled — neither occurs in this kernel.
void main(List<String> args) {
  try {
    var lcovPath = 'coverage/lcov.info';
    var root = Directory.current.path;
    for (var i = 0; i < args.length; i++) {
      switch (args[i]) {
        case '--lcov':
          lcovPath = _take(args, ++i, '--lcov');
        case '--root':
          root = _take(args, ++i, '--root');
        default:
          throw _PolicyError('unknown argument: ${args[i]}');
      }
    }
    final lcovFile = File(lcovPath);
    if (!lcovFile.existsSync()) {
      throw _PolicyError('lcov report not found: $lcovPath');
    }
    var rootPath = Directory(root).absolute.path;
    if (!rootPath.endsWith(Platform.pathSeparator)) {
      rootPath += Platform.pathSeparator;
    }

    final exemptor = _GeneratorInputExemptor(rootPath);
    final rewritten = exemptor.apply(lcovFile.readAsStringSync());
    lcovFile.writeAsStringSync(rewritten);
    exemptor.report();
  } on _PolicyError catch (error) {
    stderr.writeln('exempt_generator_input: FAIL — ${error.message}');
    exit(1);
  }
}

/// Takes args[index] or fails closed when the flag has no value.
String _take(List<String> args, int index, String flag) {
  if (index >= args.length) {
    throw _PolicyError('$flag requires a value');
  }
  return args[index];
}

/// One exempted source range: the body of a `$`-prefixed declaration.
final class _ExemptRange {
  final int start;
  final int end;
  final String declaration;

  const _ExemptRange(this.start, this.end, this.declaration);

  bool contains(int line) => line >= start && line <= end;
}

/// A fail-closed policy violation (always exit 1, never a silent pass).
final class _PolicyError implements Exception {
  final String message;

  const _PolicyError(this.message);
}

/// Applies the exemption to one lcov report.
final class _GeneratorInputExemptor {
  /// Mirrors the gate's keep-condition: the package's own hand-written `lib/`
  /// sources — `*.g.dart` / `*.zorphy.dart` build artifacts stay out of scope.
  static final _generatedSuffixes = <String>['.g.dart', '.zorphy.dart'];

  /// Generator-input archetypes: a type declaration whose simple name starts
  /// with `$` — the zorphy emitter's input convention. Class modifiers are
  /// matched so `abstract class $Foo`, `sealed class $Foo`, `final class
  /// $Foo`, `base mixin $Foo`, `extension type $Foo`, … all qualify.
  static final _declarationRe = RegExp(
    r'^\s*(?:(?:abstract|sealed|base|final|interface)\s+)*'
    r'(?:mixin\s+class\s+|mixin\s+|class\s+|enum\s+|extension\s+type\s+|'
    r'extension\s+)(\$[A-Za-z_$][A-Za-z0-9_$]*)',
  );

  final String rootPath;
  final _rangesCache = <String, List<_ExemptRange>>{};
  var _exemptedLines = 0;
  var _filesTouched = 0;

  _GeneratorInputExemptor(this.rootPath);

  /// Rewrites [lcov] in place: DA entries inside generator-input declarations
  /// are dropped and each affected record's LF/LH are recomputed.
  String apply(String lcov) {
    final out = StringBuffer();
    var record = <String>[];
    final lines = lcov.split('\n');
    // A trailing newline yields a final empty element; drop it so the rewrite
    // is byte-idempotent (otherwise each run appends one blank line).
    if (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
    for (final line in lines) {
      if (line.startsWith('SF:')) {
        record = [line];
        continue;
      }
      if (record.isNotEmpty) {
        record.add(line);
        if (line == 'end_of_record') {
          out.write(_processRecord(record));
          record = [];
        }
        continue;
      }
      out.writeln(line);
    }
    // A record left open at EOF is a malformed report — fail closed.
    if (record.isNotEmpty) {
      throw _PolicyError(
        'malformed lcov: record for ${record.first.substring(3)} '
        'is not closed by end_of_record',
      );
    }
    return out.toString();
  }

  /// Prints the summary. Each exempted line was already printed at its drop
  /// site — loud on purpose: an exemption that cannot be seen is a hole.
  void report() {
    if (_exemptedLines == 0) {
      stdout.writeln(
        'exempt_generator_input: 0 generator-input lines exempted '
        '(nothing matched the policy)',
      );
      return;
    }
    stdout.writeln(
      'exempt_generator_input: $_exemptedLines generator-input lines '
      'exempted across $_filesTouched file(s) (policy: zuraffa_core#94)',
    );
  }

  String _processRecord(List<String> record) {
    final sourcePath = record.first.substring(3).trim();
    if (!_isMeasuredSource(sourcePath)) {
      return _asText(record);
    }
    final ranges = _rangesFor(sourcePath);
    if (ranges.isEmpty) {
      return _asText(record);
    }

    var keptDa = 0;
    var keptDaHit = 0;
    var exemptedInRecord = 0;
    final out = <String>[];
    for (final line in record) {
      if (line.startsWith('DA:')) {
        final entry = _parseDa(line, sourcePath);
        final owner = _owningRange(ranges, entry.$1);
        if (owner == null) {
          keptDa++;
          if (entry.$2 > 0) {
            keptDaHit++;
          }
          out.add(line);
          continue;
        }
        stdout.writeln(
          'exempt: ${_relative(sourcePath)}:${entry.$1} (${owner.declaration})',
        );
        exemptedInRecord++;
        continue;
      }
      if (line.startsWith('LF:')) {
        out.add('LF:$keptDa');
        continue;
      }
      if (line.startsWith('LH:')) {
        out.add('LH:$keptDaHit');
        continue;
      }
      out.add(line);
    }
    if (exemptedInRecord > 0) {
      _exemptedLines += exemptedInRecord;
      _filesTouched++;
    }
    return _asText(out);
  }

  _ExemptRange? _owningRange(List<_ExemptRange> ranges, int line) {
    for (final range in ranges) {
      if (range.contains(line)) {
        return range;
      }
    }
    return null;
  }

  bool _isMeasuredSource(String sourcePath) {
    if (!sourcePath.startsWith(rootPath)) {
      return false;
    }
    for (final suffix in _generatedSuffixes) {
      if (sourcePath.endsWith(suffix)) {
        return false;
      }
    }
    return true;
  }

  /// Scans the source once per file and returns the body ranges of every
  /// `$`-prefixed type declaration. Comments and string literals are masked
  /// before scanning, so `$` names inside documentation or strings never
  /// match, and brace matching only ever sees real code braces.
  List<_ExemptRange> _rangesFor(String sourcePath) {
    return _rangesCache.putIfAbsent(sourcePath, () {
      final file = File(sourcePath);
      if (!file.existsSync()) {
        throw _PolicyError(
          'measured source missing on disk: $sourcePath — the lcov report '
          'is stale; rerun the suite before exempting',
        );
      }
      return _scan(file.readAsStringSync(), sourcePath);
    });
  }

  List<_ExemptRange> _scan(String source, String sourcePath) {
    final masked = _maskNonCode(source);
    final lineStarts = <int>[0];
    for (var i = 0; i < masked.length; i++) {
      if (masked.codeUnitAt(i) == 0x0A) {
        lineStarts.add(i + 1);
      }
    }

    int lineAt(int offset) {
      var low = 0;
      var high = lineStarts.length - 1;
      while (low < high) {
        final mid = (low + high + 1) >> 1;
        if (lineStarts[mid] <= offset) {
          low = mid;
        } else {
          high = mid - 1;
        }
      }
      return low + 1;
    }

    final ranges = <_ExemptRange>[];
    final lines = masked.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final match = _declarationRe.firstMatch(lines[i]);
      if (match == null) {
        continue;
      }
      final declaration = match.group(1)!;
      final headerStart = lineStarts[i] + match.start;
      final braceOffset = masked.indexOf('{', headerStart);
      final semiOffset = masked.indexOf(';', headerStart);
      // A `;` before the first `{` is a braceless declaration (`extension type
      // $Foo = int;`): its range is the declaration line only, so a later
      // declaration's body is never bound to this `$` name. Without this guard
      // the brace search would scan the whole rest of the file and over-exempt.
      final openOffset =
          (semiOffset >= 0 && (braceOffset < 0 || semiOffset < braceOffset))
          ? -1
          : braceOffset;
      if (openOffset < 0) {
        // No body brace (a braceless declaration form): a declaration with no
        // body carries no executable lines, so the range stays on the
        // declaration line itself and exempts nothing.
        ranges.add(_ExemptRange(i + 1, i + 1, declaration));
        continue;
      }
      var depth = 0;
      var closeOffset = -1;
      for (var j = openOffset; j < masked.length; j++) {
        final unit = masked.codeUnitAt(j);
        if (unit == 0x7B) {
          depth++;
        } else if (unit == 0x7D) {
          depth--;
          if (depth == 0) {
            closeOffset = j;
            break;
          }
        }
      }
      if (closeOffset < 0) {
        throw _PolicyError(
          'unbalanced braces in $declaration '
          '(${_relative(sourcePath)}:${i + 1}) — refusing to exempt a range '
          'the scanner cannot bound',
        );
      }
      ranges.add(_ExemptRange(i + 1, lineAt(closeOffset), declaration));
    }
    return ranges;
  }

  /// Returns [source] with every character outside code positions (comments,
  /// string literals) replaced by a space; newlines are preserved so line
  /// numbers stay meaningful. Escapes and triple-quoted strings are handled;
  /// nested string-literal interpolation is out of scope (documented above).
  String _maskNonCode(String source) {
    final out = StringBuffer();
    var i = 0;
    while (i < source.length) {
      final here = source.codeUnitAt(i);
      final next = i + 1 < source.length ? source.codeUnitAt(i + 1) : -1;

      // Line comment: mask to end of line (the newline itself stays).
      if (here == 0x2F && next == 0x2F) {
        while (i < source.length && source.codeUnitAt(i) != 0x0A) {
          out.write(' ');
          i++;
        }
        continue;
      }

      // Block comment (Dart block comments nest).
      if (here == 0x2F && next == 0x2A) {
        var depth = 0;
        while (i < source.length) {
          final unit = source.codeUnitAt(i);
          final after = i + 1 < source.length ? source.codeUnitAt(i + 1) : -1;
          if (unit == 0x2F && after == 0x2A) {
            depth++;
            out.write('  ');
            i += 2;
            continue;
          }
          if (unit == 0x2A && after == 0x2F && depth > 0) {
            depth--;
            out.write('  ');
            i += 2;
            continue;
          }
          out.write(unit == 0x0A ? '\n' : ' ');
          i++;
        }
        continue;
      }

      // String literal: '…', "…", '''…''', """…""", with an optional r prefix.
      var quoteOffset = -1;
      var isRaw = false;
      if (here == 0x27 || here == 0x22) {
        quoteOffset = i;
      } else if (here == 0x72 && (next == 0x27 || next == 0x22)) {
        quoteOffset = i + 1;
        isRaw = true;
      }
      if (quoteOffset >= 0) {
        final quote = source.codeUnitAt(quoteOffset);
        final triple =
            quoteOffset + 2 < source.length &&
            source.codeUnitAt(quoteOffset + 1) == quote &&
            source.codeUnitAt(quoteOffset + 2) == quote;
        // Mask the prefix (an `r`, when raw) and the opening delimiter.
        out.write(' ' * (quoteOffset - i + (triple ? 3 : 1)));
        i = quoteOffset + (triple ? 3 : 1);
        var closed = false;
        while (i < source.length) {
          final unit = source.codeUnitAt(i);
          if (!isRaw && unit == 0x5C) {
            // Escape pair: mask it, but keep a newline a newline so line
            // numbers never shift (a line continuation inside a multiline
            // string is legal Dart).
            out.write(' ');
            i++;
            if (i < source.length) {
              final escaped = source.codeUnitAt(i);
              out.write(escaped == 0x0A ? '\n' : ' ');
              i++;
            }
            continue;
          }
          if (triple) {
            if (unit == quote &&
                i + 2 < source.length &&
                source.codeUnitAt(i + 1) == quote &&
                source.codeUnitAt(i + 2) == quote) {
              out.write('   ');
              i += 3;
              closed = true;
              break;
            }
          } else if (unit == quote) {
            out.write(' ');
            i++;
            closed = true;
            break;
          }
          out.write(unit == 0x0A ? '\n' : ' ');
          i++;
        }
        if (!closed) {
          throw _PolicyError(
            'unterminated string literal in a measured source',
          );
        }
        continue;
      }

      out.writeCharCode(here);
      i++;
    }
    return out.toString();
  }

  (int, int) _parseDa(String line, String sourcePath) {
    final parts = line.substring(3).split(',');
    final lineNo = int.tryParse(parts.first.trim());
    final hits = parts.length > 1 ? int.tryParse(parts[1].trim()) : null;
    if (lineNo == null || hits == null) {
      throw _PolicyError(
        'malformed DA entry in the record for $sourcePath: $line',
      );
    }
    return (lineNo, hits);
  }

  String _relative(String sourcePath) {
    return sourcePath.startsWith(rootPath)
        ? sourcePath.substring(rootPath.length)
        : sourcePath;
  }

  String _asText(List<String> lines) =>
      lines.isEmpty ? '' : '${lines.join('\n')}\n';
}
