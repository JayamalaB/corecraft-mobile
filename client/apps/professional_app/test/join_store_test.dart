import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/join/join_store.dart';

/// A fake server: join-options like the real one; register answers [registerStatus].
Dio _fakeDio({int registerStatus = 201, List<Object?>? sent}) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.path == '/professional/join-options') {
          return handler.resolve(
            Response(requestOptions: options, data: {
              'data': {
                'skills': [
                  {'id': 'cat1', 'name': 'CCTV'},
                  {'id': 'cat2', 'name': 'Plumbing'},
                ],
                'cities': ['Coimbatore', 'Tiruppur'],
                'documentTypes': [
                  {'type': 'aadhaar', 'label': 'Aadhaar card'},
                  {'type': 'address_proof', 'label': 'Address proof'},
                ],
              },
            }),
          );
        }
        sent?.add(options.data);
        if (registerStatus == 201) {
          return handler.resolve(Response(requestOptions: options, statusCode: 201, data: {'data': <String, Object>{}}));
        }
        return handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response(
              requestOptions: options,
              statusCode: registerStatus,
              data: {
                'error': {'message': 'This mobile number already has a CoreCraft partner account.'},
              },
            ),
          ),
        );
      },
    ),
  );

void main() {
  test('loads the lists and starts with Mon–Sat 09:00–18:00 and one document', () async {
    final store = JoinStore(_fakeDio());
    await store.loadOptions();
    expect(store.stage, JoinStage.ready);
    expect(store.options!.skills.map((s) => s.name), ['CCTV', 'Plumbing']);
    expect(store.options!.cities, ['Coimbatore', 'Tiruppur']);
    expect(store.workingDays, {'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'});
    expect(store.documents.single.type, 'aadhaar');
  });

  test('says what is missing, step by step', () async {
    final store = JoinStore(_fakeDio());
    await store.loadOptions();
    expect(store.aboutYouProblem, 'Enter your full name');
    store.name = 'Ravi Kumar';
    store.email = 'ravi@';
    expect(store.aboutYouProblem, 'Enter a valid email, or leave it empty');
    store.email = '';
    expect(store.aboutYouProblem, 'Pick your city');
    store.city = 'Coimbatore';
    expect(store.aboutYouProblem, 'Pick at least one skill');
    store.skillIds.add('cat1');
    expect(store.aboutYouProblem, isNull);

    expect(store.workAndIdProblem, 'Enter the number of each document');
    store.documents.single.number = '1234 5678 9012';
    store.workingFrom = '18:00';
    store.workingTo = '09:00';
    expect(store.workAndIdProblem, '"From" must be before "Until"');
    store.workingFrom = '09:00';
    store.workingTo = '18:00';
    store.documents.add(JoinDocument(type: 'aadhaar', number: 'X123'));
    expect(store.workAndIdProblem, 'Each document type can be added only once');
    store.documents.removeLast();
    expect(store.workAndIdProblem, isNull);
  });

  test('sends only the admin panel fields, days Monday first, no phone or status', () async {
    final sent = <Object?>[];
    final store = JoinStore(_fakeDio(sent: sent));
    await store.loadOptions();
    store
      ..name = ' Ravi Kumar '
      ..city = 'Coimbatore'
      ..experienceYears = 6
      ..skillIds.addAll(['cat2', 'cat1'])
      ..workingDays.clear()
      ..workingDays.addAll(['Sat', 'Mon']);
    store.documents.single.number = ' 1234 5678 9012 ';

    expect(await store.submit(), isTrue);
    expect(store.stage, JoinStage.done);
    expect(sent.single, {
      'name': 'Ravi Kumar',
      'city': 'Coimbatore',
      'experienceYears': 6,
      'skills': ['cat2', 'cat1'],
      'workingDays': ['Mon', 'Sat'],
      'workingFrom': '09:00',
      'workingTo': '18:00',
      'documents': [
        {'docType': 'aadhaar', 'number': '1234 5678 9012'},
      ],
    });
  });

  test('already a partner: shows the server message and offers the account', () async {
    final store = JoinStore(_fakeDio(registerStatus: 409));
    await store.loadOptions();
    store
      ..name = 'Ravi Kumar'
      ..city = 'Coimbatore'
      ..skillIds.add('cat1');
    store.documents.single.number = 'AP-207';

    expect(await store.submit(), isFalse);
    expect(store.alreadyRegistered, isTrue);
    expect(store.errorMessage, 'This mobile number already has a CoreCraft partner account.');
    expect(store.stage, JoinStage.ready);
  });

  test('nothing is sent while something is missing', () async {
    final sent = <Object?>[];
    final store = JoinStore(_fakeDio(sent: sent));
    await store.loadOptions();
    expect(await store.submit(), isFalse);
    expect(store.errorMessage, 'Enter your full name');
    expect(sent, isEmpty);
  });
}
