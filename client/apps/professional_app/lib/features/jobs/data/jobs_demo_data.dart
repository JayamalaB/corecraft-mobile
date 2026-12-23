// DEMO DATA — for building the UI before the APIs exist.
// Phase 3 replaces this with GET /professional/jobs (cases assigned to or offered to this
// partner, from MongoDB). Dates are relative to today so the screens always look current.

import '../domain/job.dart';

DateTime _day(int offset, [int hour = 0, int minute = 0]) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset, hour, minute);
}

/// Days until next Monday (1–7), so the offered job is always in the future.
int get _nextMonday => 8 - DateTime.now().weekday;

List<Job> demoJobs() => [
      // The open offer shown on Home and on the Job request screen (mock pages 6 and 7).
      Job(
        id: 'CC1051',
        title: 'Biometric attendance setup',
        start: _day(_nextMonday, 14),
        end: _day(_nextMonday, 17),
        area: 'Gandhipuram',
        city: 'Coimbatore',
        distanceKm: 12,
        customerName: 'Arun Textiles',
        customerType: 'Office',
        address: '48, Cross Cut Road, Gandhipuram, Coimbatore',
        customerPhone: '+91 98430 11223',
        amount: 14750,
        paymentMode: PaymentMode.paidOnline,
        status: JobStatus.requested,
        respondBy: DateTime.now().add(const Duration(minutes: 9, seconds: 42)),
        requirements: const {
          'Devices': '2 fingerprint + face units',
          'Employees': 'About 40',
          'Mounting': 'Wall, near entry door',
          'Software': 'Connect to office PC',
        },
        sitePhotoLabels: const ['Entry', 'Office'],
        checklist: [
          ChecklistItem('Mount 2 units near the entry door'),
          ChecklistItem('Enrol about 40 employees'),
          ChecklistItem('Connect the devices to the office PC'),
          ChecklistItem('Show HR how to download reports'),
        ],
      ),

      // In progress today (mock page 8).
      Job(
        id: 'CC1042',
        title: 'CCTV installation',
        detail: '4 cameras',
        start: _day(0, 10),
        end: _day(0, 13),
        area: 'Kovai Road',
        city: 'Pollachi',
        distanceKm: 3,
        customerName: 'Priya Sundaram',
        customerType: 'Home',
        address: '12, Kovai Road, Pollachi',
        customerPhone: '+91 90031 45678',
        amount: 18900,
        paymentMode: PaymentMode.paidOnline,
        status: JobStatus.inProgress,
        checklist: [
          ChecklistItem('Mount 2 dome and 2 bullet cameras', done: true),
          ChecklistItem('Lay cabling to DVR', done: true),
          ChecklistItem('Configure DVR and hard disk'),
          ChecklistItem('Set up mobile viewing for customer'),
        ],
        beforePhotos: ['Gate, before'],
      ),

      // Upcoming (mock page 9).
      Job(
        id: 'CC1047',
        title: 'LAN cabling · Office',
        start: _day(0, 15, 30),
        end: _day(0, 18),
        area: 'Kovai Road',
        city: 'Pollachi',
        distanceKm: 4,
        customerName: 'Sri Balaji Traders',
        customerType: 'Office',
        address: '7, Kovai Road, Pollachi',
        customerPhone: '+91 94433 22110',
        amount: 6800,
        paymentMode: PaymentMode.payAfterJob,
        status: JobStatus.accepted,
        checklist: [
          ChecklistItem('Run Cat6 cable to 8 desks'),
          ChecklistItem('Crimp and test every point'),
          ChecklistItem('Label the patch panel'),
        ],
      ),
      Job(
        id: 'CC1046',
        title: 'CCTV installation',
        detail: '6 cameras',
        start: _day(2, 10),
        end: _day(2, 14),
        area: 'Mahalingapuram',
        city: 'Pollachi',
        distanceKm: 5,
        customerName: 'Meena R',
        customerType: 'Home',
        address: '22, Mahalingapuram Main Road, Pollachi',
        customerPhone: '+91 99940 55667',
        amount: 22420,
        paymentMode: PaymentMode.paidOnline,
        status: JobStatus.accepted,
        checklist: [
          ChecklistItem('Mount 4 dome and 2 bullet cameras'),
          ChecklistItem('Lay cabling to NVR'),
          ChecklistItem('Configure NVR and hard disk'),
          ChecklistItem('Set up mobile viewing for customer'),
        ],
      ),

      // Completed — these feed the Earnings tab (mock page 10).
      _done('CC1039', 'Biometric machine service', 'Karthik R', 2400, 1, PayoutStatus.pending),
      _done('CC1036', 'CCTV repair', 'Lakshmi Stores', 1200, 2, PayoutStatus.paid),
      _done('CC1033', 'Network setup · Shop', 'Kumar Mobiles', 4800, 4, PayoutStatus.paid),
      _done('CC1028', 'Wi-Fi setup · Home', 'Deepa S', 1500, 8, PayoutStatus.paid),
      _done('CC1024', 'Video door phone', 'Ramesh K', 3200, 11, PayoutStatus.paid),
      _done('CC1019', 'Inverter and UPS', 'Anand Textiles', 2800, 17, PayoutStatus.paid),
    ];

Job _done(String id, String title, String customer, int amount, int daysAgo, PayoutStatus payout) => Job(
      id: id,
      title: title,
      start: _day(-daysAgo, 11),
      end: _day(-daysAgo, 13),
      area: 'Pollachi',
      city: 'Pollachi',
      distanceKm: 4,
      customerName: customer,
      customerType: 'Home',
      address: 'Pollachi',
      customerPhone: '+91 90000 00000',
      amount: amount,
      paymentMode: PaymentMode.paidOnline,
      status: JobStatus.completed,
      completedAt: _day(-daysAgo, 13),
      payoutStatus: payout,
    );

/// Reasons offered when rejecting a job.
/// TODO(dynamic): load from the decline_reasons collection (managed by admin).
const demoRejectReasons = [
  'Not available at that time',
  'Too far from my area',
  'Not my skill',
  'Already have a job then',
  'Other',
];
