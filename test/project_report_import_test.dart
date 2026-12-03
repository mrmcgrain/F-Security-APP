import 'package:fsecurity/models/host_map.dart';
import 'package:fsecurity/services/host_map_service.dart';
import 'package:flutter_test/flutter_test.dart';

const sessionPath = '/fixtures/project-a/session-01';
const sessionName = 'project-a/session-01';

Future<HostMap> parseReports(Map<String, String> reports) {
  return HostMapService.parse(
    sessionPath,
    sessionName,
    readFile: (path) async => reports[path] ?? '',
  );
}

void main() {
  test(
    'Nmap report reads open TCP and UDP and skips closed or filtered',
    () async {
      final map = await parseReports({
        '$sessionPath/nmap.txt': '''
Nmap scan report for 192.0.2.20
PORT     STATE    SERVICE
8080/tcp open     http-proxy
80/tcp   closed   http
53/udp   open     domain
25/tcp   filtered smtp
''',
      });

      expect(map.sessionName, sessionName);
      expect(map.sessionPath, sessionPath);
      expect(map.hosts.single.ip, '192.0.2.20');
      expect(map.hosts.single.ports.map((port) => port.toString()), [
        '53/udp',
        '8080/tcp',
      ]);
    },
  );

  test(
    'overlapping reports merge by host, port number, and protocol',
    () async {
      final map = await parseReports({
        '$sessionPath/nmap.txt': '''
Nmap scan report for 192.0.2.20
53/udp open domain
53/tcp open domain
''',
        '$sessionPath/fscan.txt': '''
[*] 192.0.2.20:53 open
[*] 192.0.2.20:53 open
[*] 192.0.2.3:443 open
''',
      });

      expect(map.hosts.map((host) => host.ip), ['192.0.2.3', '192.0.2.20']);
      expect(map.hosts.first.ports.single.toString(), '443/tcp');
      expect(
        map.hosts.last.ports.map((port) => port.toString()),
        unorderedEquals(['53/tcp', '53/udp']),
      );
    },
  );

  test('missing or empty reports leave the host map empty', () async {
    final map = await parseReports({'$sessionPath/nmap.txt': ''});

    expect(map.isEmpty, isTrue);
  });
}
