# e-clearance-mobile

## Student API integration

For the Android emulator, start the backend on port 4000 with the documented
isolated Student database and Mailpit configuration. Then run:

```sh
flutter run --dart-define=STUDENT_DEMO=false --dart-define=API_BASE_URL=http://10.0.2.2:4000/api/v1
```

Follow the [Student API handoff](https://github.com/ibad-r/e-clearance-management-system/blob/c4625338f2639956ceb43369f9f4bb1bf99f85bb/docs/implementation/student-flutter-handoff.md)
for the backend configuration and fictional acceptance fixtures.

## Student prototype

Run the app with device-local Student data.

```sh
flutter run --dart-define=STUDENT_DEMO=true
```

Choose Student access and use the prefilled demo login or create an account
with a fictional student email. The signup verification code is `123456`.
To complete the clearance demo, submit a request, open Fee & Dues, and submit
and accept the sample receipt. Then tap **Dobara Verify**. Select **Server 503**
or **Not resolved** to exercise retry, and select **Auto** to run the normal
mock recheck again.
