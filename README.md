# e-clearance-mobile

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
