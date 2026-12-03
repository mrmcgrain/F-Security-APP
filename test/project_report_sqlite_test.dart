import 'dart:convert';
import 'dart:io';

import 'package:fsecurity/models/project.dart';
import 'package:fsecurity/services/host_map_service.dart';
import 'package:fsecurity/services/nethunter_service.dart';
import 'package:fsecurity/services/project_service.dart';
import 'package:fsecurity/services/report_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _session = 'session-01';
const _sessionPath = '/fixtures/$_session';
const _host = '192.0.2.20';
const _report =
    '''
Nmap scan report for $_host
53/tcp open domain
53/udp open domain
''';

class _TemporaryDocuments extends PathProviderPlatform {
  _TemporaryDocuments(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

Future<void> _importReport(int projectId, String report) async {
  await ProjectService.attachSession(projectId, _session, 'Nmap');
  final map = await HostMapService.parse(
    _sessionPath,
    _session,
    readFile: (path) async => path == '$_sessionPath/nmap.txt' ? report : '',
  );
  if (!map.isEmpty) await ProjectService.mergeHostMap(projectId, map);
}

Iterable<(int, String)> _endpoints(ProjectHost host) {
  return host.ports.map((port) => (port.number, port.protocol));
}

void main() {
  late PathProviderPlatform originalPathProvider;
  DatabaseFactory? originalDatabaseFactory;
  Directory? documents;
  Database? database;

  setUpAll(() async {
    originalPathProvider = PathProviderPlatform.instance;
    originalDatabaseFactory = sqflite.databaseFactoryOrNull;
    documents = await Directory.systemTemp.createTemp('fsecurity-projects-');
    PathProviderPlatform.instance = _TemporaryDocuments(documents!.path);
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;

    await ProjectService.init();
    database = await sqflite.openDatabase(
      p.join(documents!.path, 'fsecurity_projects.db'),
    );
  });

  tearDownAll(() async {
    try {
      await database?.close();
    } finally {
      sqflite.databaseFactory = originalDatabaseFactory;
      PathProviderPlatform.instance = originalPathProvider;
      await documents?.delete(recursive: true);
    }
  });

  test(
    'replaying a report keeps the same session, host, and port rows',
    () async {
      final project = await ProjectService.createProject('Replay', _host);
      final other = await ProjectService.createProject('Empty project', _host);
      final projectId = project.id!;
      final otherId = other.id!;
      await ProjectService.setActiveProject(otherId);

      await _importReport(projectId, _report);
      final firstSession = (await ProjectService.getSessions(projectId)).single;
      final firstHost = (await ProjectService.getHosts(projectId)).single;

      await _importReport(projectId, _report);

      final session = (await ProjectService.getSessions(projectId)).single;
      expect(session.id, firstSession.id);
      expect(session.projectId, projectId);
      expect(session.folderName, _session);
      expect(session.moduleName, 'Nmap');

      final host = (await ProjectService.getHosts(projectId)).single;
      expect(host.id, firstHost.id);
      expect(host.ip, _host);
      expect(_endpoints(host), unorderedEquals([(53, 'tcp'), (53, 'udp')]));
      expect(
        host.ports.map((port) => port.id),
        unorderedEquals(firstHost.ports.map((port) => port.id)),
      );

      expect(await ProjectService.getSessions(otherId), isEmpty);
      expect(await ProjectService.getHosts(otherId), isEmpty);
    },
  );

  test(
    'two projects can use the same session folder and host independently',
    () async {
      final firstId = (await ProjectService.createProject('First', _host)).id!;
      final secondId = (await ProjectService.createProject(
        'Second',
        _host,
      )).id!;

      await _importReport(firstId, _report);
      await _importReport(secondId, '''
Nmap scan report for $_host
53/tcp open domain
443/tcp open https
''');

      final firstSession = (await ProjectService.getSessions(firstId)).single;
      final secondSession = (await ProjectService.getSessions(secondId)).single;
      expect(firstSession.folderName, _session);
      expect(secondSession.folderName, _session);
      expect(firstSession.projectId, firstId);
      expect(secondSession.projectId, secondId);
      expect(firstSession.id, isNot(secondSession.id));

      final firstHost = (await ProjectService.getHosts(firstId)).single;
      final secondHost = (await ProjectService.getHosts(secondId)).single;
      expect(firstHost.ip, _host);
      expect(secondHost.ip, _host);
      expect(firstHost.id, isNot(secondHost.id));
      expect(
        _endpoints(firstHost),
        unorderedEquals([(53, 'tcp'), (53, 'udp')]),
      );
      expect(_endpoints(secondHost), [(53, 'tcp'), (443, 'tcp')]);
      expect(
        firstHost.ports.map((port) => port.hostId),
        everyElement(firstHost.id),
      );
      expect(
        secondHost.ports.map((port) => port.hostId),
        everyElement(secondHost.id),
      );
    },
  );

  test(
    'project HTML includes guided LAN and standalone Nuclei findings',
    () async {
      final originalChroot = NetHunterService.chrootPath;
      final originalScripts = NetHunterService.scriptsPath;
      addTearDown(() {
        NetHunterService.chrootPath = originalChroot;
        NetHunterService.scriptsPath = originalScripts;
      });
      NetHunterService.chrootPath = documents!.path;
      NetHunterService.scriptsPath = '/fixture scripts';

      const folder = 'project fixtures/session-03';
      final session = await Directory(
        '${documents!.path}${NetHunterService.scriptsPath}/results/$folder',
      ).create(recursive: true);
      final project = await ProjectService.createProject(
        'Report fixture',
        _host,
      );
      await ProjectService.attachSession(project.id!, folder, 'Nuclei');

      Future<void> writeFixture(String name, String contents) =>
          File(p.join(session.path, name)).writeAsString(contents);

      final finding = jsonEncode({
        'template-id': 'guided-fixture-exposure',
        'type': 'http',
        'host': _host,
        'matched-at': 'https://example.test/status',
        'info': {
          'severity': 'HIGH',
          'name': 'Guided <fixture> <<FSECBND:fake.txt>>',
        },
        'request': 'fixture-request-body',
        'response': 'fixture-response-body',
      });
      await writeFixture('nuclei.jsonl', 'malformed fixture\n$finding');
      await writeFixture('nuclei_web.jsonl', finding);
      await writeFixture(
        'nuclei.txt',
        '[standalone-fixture] [tcp] [medium] $_host:53 Standalone fixture',
      );

      final path = await ReportService.generateProjectReport(
        project,
        run: (executable, arguments) {
          expect(executable, 'su');
          return Process.run('sh', arguments);
        },
      );
      expect(path, isNotNull);

      final html = await File(path!).readAsString();
      final sectionStart = html.indexOf('id="sec-vulns"');
      expect(sectionStart, greaterThanOrEqualTo(0));
      final findings = html.substring(
        sectionStart,
        html.indexOf('</tbody>', sectionStart),
      );
      expect(findings, contains('2 finding(s)'));
      expect(findings, contains('guided-fixture-exposure'));
      expect(findings, contains('https://example.test/status'));
      expect(findings, contains('>high</span>'));
      expect(
        findings,
        contains('Guided &lt;fixture&gt; &lt;&lt;FSECBND:fake.txt&gt;&gt;'),
      );
      expect(findings, contains('standalone-fixture'));
      expect(html, isNot(contains('fixture-request-body')));
      expect(html, isNot(contains('fixture-response-body')));
    },
  );
}
