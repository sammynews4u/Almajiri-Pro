// A short-lived integration client driven through stdin by the Django browser test.
// Never output credentials, checkout tokens or cookies.
import 'dart:convert';
import 'dart:io';

import 'package:almajiripro/data/pilot_api.dart';

Future<void> main(List<String> args) async {
  final client = PilotApi(Uri.parse(args.single), testLoopback: true);
  final input = stdin.transform(utf8.decoder).transform(const LineSplitter());
  String? token;
  try {
    await for (final line in input) {
      final cmd = Map<String, String>.from(jsonDecode(line));
      final op = cmd.remove('op')!;
      if (op == 'sponsor') cmd['token'] = token!;
      final data = await client.send(op, op == 'state' ? null : cmd);
      data.remove('csrf');
      if (op == 'quote') token = data['quote'].remove('token');
      stdout.writeln(jsonEncode(data));
      if (op == 'logout') break;
    }
  } finally {
    client.close();
  }
}
