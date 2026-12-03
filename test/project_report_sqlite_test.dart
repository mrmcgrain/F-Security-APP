import 'dart:io';

import 'package:fsecurity/models/project.dart';
import 'package:fsecurity/services/host_map_service.dart';
import 'package:fsecurity/services/project_service.dart';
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
}
