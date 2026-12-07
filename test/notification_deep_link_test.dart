import 'package:dharm_guru_shrinkhala/services/notification_deep_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('booking payload opens My Bookings on that booking', () {
    final NotificationDeepLink link = NotificationDeepLink.parse(
      <String, String>{'target': 'booking:abc123'},
    );
    expect(link.target, NotificationTarget.myBookings);
    expect(link.bookingId, 'abc123');
  });

  test('booking payload without an id falls back to consult', () {
    final NotificationDeepLink link = NotificationDeepLink.parse(
      <String, String>{'target': 'booking:'},
    );
    expect(link.target, NotificationTarget.consult);
    expect(link.bookingId, isNull);
  });
}
