# Zenith FTP client patch

This is the MIT-licensed `ftpconnect` 3.0.0 package, vendored so FTPS can use
strict TLS verification. The upstream 3.0.0 FTP socket code accepted every
certificate for implicit FTPS, explicit FTPS, and FTPS data sockets.

`lib/src/ftp/ftp_socket.dart` removes those unconditional accept callbacks and
passes the configured hostname to the explicit TLS upgrade. The Dart runtime
therefore validates the peer certificate against trusted roots and the server
hostname. Do not add an `onBadCertificate` callback that returns `true`.

The FTP socket also fails closed when the server rejects `PBSZ 0` or `PROT P`,
rather than continuing while the server has not confirmed protected transfers.

The FTP client remains available under its original MIT license in `LICENSE`.
The rest of its source is unchanged from the 3.0.0 pub.dev release.
