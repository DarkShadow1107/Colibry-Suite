import 'package:flutter_test/flutter_test.dart';
import 'package:ftpconnect/ftpconnect.dart';
import 'package:ftpconnect/src/ftp/ftp_reply.dart';
import 'package:ftpconnect/src/ftp/ftp_socket.dart';

class _ProtectionSocket extends FTPSocket {
  _ProtectionSocket(this.replies)
    : super('example.test', 21, SecurityType.ftpes, const Logger(), 1);

  final List<int> replies;
  final commands = <String>[];

  @override
  Future<FTPReply> sendCommand(String command, {bool shouldWait = true}) async {
    commands.add(command);
    return FTPReply(replies[commands.length - 1], 'test reply');
  }
}

void main() {
  test('FTPS requires both protection commands to succeed', () async {
    final accepted = _ProtectionSocket([200, 200]);
    await accepted.requirePrivateDataProtection();
    expect(accepted.commands, ['PBSZ 0', 'PROT P']);

    final bufferRejected = _ProtectionSocket([500]);
    await expectLater(
      bufferRejected.requirePrivateDataProtection(),
      throwsA(isA<FTPConnectException>()),
    );
    expect(bufferRejected.commands, ['PBSZ 0']);

    final privacyRejected = _ProtectionSocket([200, 534]);
    await expectLater(
      privacyRejected.requirePrivateDataProtection(),
      throwsA(isA<FTPConnectException>()),
    );
    expect(privacyRejected.commands, ['PBSZ 0', 'PROT P']);
  });
}
