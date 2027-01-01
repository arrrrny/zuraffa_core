import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// zuraffa_core#827 — the default lease owner must be the stable
/// per-process identity `<host>-<pid>-<bootId>`, not a random
/// per-instantiation id, so the umbrella can eventually re-export
/// core's `ZuraffaBootstrap` as a single identity without regressing
/// the stable default.
void main() {
  group('ProcessIdempotencyOwnerProvider default owner (issue 827)', () {
    test('the default owner is <host>-<pid>-<bootId>, not a bare id', () {
      final ownerId = ProcessIdempotencyOwnerProvider().ownerId;
      expect(
        ownerId,
        matches(RegExp('^${RegExp.escape(Platform.localHostname)}-$pid-.+\$')),
        reason:
            'the default lease owner must carry the host and pid prefix '
            'and a boot id, got: $ownerId',
      );
      expect(ownerId, isNot('$pid'), reason: 'a bare pid is not the stable id');
    });

    test(
      'the default owner is stable for the process across instantiations',
      () {
        final first = ProcessIdempotencyOwnerProvider().ownerId;
        final second = ProcessIdempotencyOwnerProvider().ownerId;
        expect(
          second,
          first,
          reason: 'the default owner must not change per instantiation',
        );
      },
    );

    test('an explicit ownerId still overrides the default', () {
      expect(ProcessIdempotencyOwnerProvider('fixed').ownerId, 'fixed');
    });
  });

  group('boot-id ladder (issue 827 seams)', () {
    test('procfs boot id wins on linux', () {
      expect(
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: true,
          isMacOS: false,
          procBootId: 'proc-abc',
        ),
        'proc-abc',
      );
    });

    test('an empty procfs id falls through to the fallback on linux', () {
      expect(
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: true,
          isMacOS: false,
          procBootId: '',
        ),
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: false,
          isMacOS: false,
        ),
      );
    });

    test('the macOS sysctl value wins when it returns a non-blank id', () {
      expect(
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: false,
          isMacOS: true,
          sysctl: (executable, arguments) {
            expect(executable, 'sysctl');
            expect(arguments, <String>['-n', 'kern.bootsessionuuid']);
            return '  mac-boot  ';
          },
        ),
        'mac-boot',
      );
    });

    test('a blank macOS sysctl id falls through to the fallback', () {
      expect(
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: false,
          isMacOS: true,
          sysctl: (executable, arguments) => '   ',
        ),
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: false,
          isMacOS: false,
        ),
      );
    });

    test('a throwing macOS sysctl probe falls through to the fallback', () {
      expect(
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: false,
          isMacOS: true,
          sysctl: (executable, arguments) =>
              throw ProcessException('sysctl', arguments, 'boom'),
        ),
        ProcessIdempotencyOwnerProvider.resolveBootId(
          isLinux: false,
          isMacOS: false,
        ),
      );
    });

    test('no platform boot id yields the per-isolate fallback', () {
      final id = ProcessIdempotencyOwnerProvider.resolveBootId(
        isLinux: false,
        isMacOS: false,
      );
      expect(id, isNotEmpty);
      expect(
        RegExp(r'^[0-9a-f]+$').hasMatch(id),
        isTrue,
        reason: 'the fallback is a hex microseconds timestamp',
      );
    });

    test('the default macOS probe (no injected sysctl) still resolves', () {
      final id = ProcessIdempotencyOwnerProvider.resolveBootId(
        isLinux: false,
        isMacOS: true,
      );
      expect(id, isNotEmpty);
    });
  });

  group('reader seams (issue 827)', () {
    test('readBootIdFile returns null for a missing path', () {
      expect(
        ProcessIdempotencyOwnerProvider.readBootIdFile(
          '/nonexistent/boot_id_827',
        ),
        isNull,
      );
    });

    test(
      'readBootIdFile returns null when the read throws FileSystemException',
      () {
        final dir = Directory.systemTemp.createTempSync('bootid-827-');
        addTearDown(() => dir.deleteSync(recursive: true));
        final f = File('${dir.path}/boot_id')..writeAsStringSync('abc');
        expect(
          ProcessIdempotencyOwnerProvider.readBootIdFile(
            f.path,
            read: () => throw FileSystemException('boom', 'boot_id'),
          ),
          isNull,
        );
      },
    );

    test('readBootIdFile returns null for an empty file', () {
      final dir = Directory.systemTemp.createTempSync('bootid-827-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final empty = File('${dir.path}/boot_id')..writeAsStringSync('');
      expect(
        ProcessIdempotencyOwnerProvider.readBootIdFile(empty.path),
        isNull,
      );
    });

    test('readBootIdFile trims and returns a real file id', () {
      final dir = Directory.systemTemp.createTempSync('bootid-827-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final f = File('${dir.path}/boot_id')
        ..writeAsStringSync('  abc-deadbeef \n');
      expect(
        ProcessIdempotencyOwnerProvider.readBootIdFile(f.path),
        'abc-deadbeef',
      );
    });

    test('readBootIdFile reads the real procfs boot id on this host', () {
      final id = ProcessIdempotencyOwnerProvider.readBootIdFile(
        '/proc/sys/kernel/random/boot_id',
      );
      if (Platform.isLinux || Platform.isAndroid) {
        expect(id, isNotEmpty);
      }
    });

    test('runProcess returns stdout on exit 0', () {
      expect(
        ProcessIdempotencyOwnerProvider.runProcess('/bin/echo', <String>['hi']),
        'hi\n',
      );
      // /usr/bin/true and /usr/bin/false exist on Linux and macOS (unlike
      // /bin/true and /bin/false, which are Linux-only), so the exit branches
      // below are driven on any host.
      expect(
        ProcessIdempotencyOwnerProvider.runProcess('/usr/bin/true', <String>[]),
        isNotNull,
      );
    });

    test('runProcess returns null on a non-zero exit', () {
      expect(
        ProcessIdempotencyOwnerProvider.runProcess(
          '/usr/bin/false',
          <String>[],
        ),
        isNull,
      );
    });
  });
}
