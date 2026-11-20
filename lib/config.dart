// Paste the values from Supabase: Project Settings -> API / Data API.
// Use the Project URL and the publishable (anon) key ONLY.
// Never put the secret or service_role key in the app.
const supabaseUrl = 'https://euabvvqtmhxymkxblpuk.supabase.co';
const supabaseKey = 'sb_publishable_Jq2gakcIRNQtKbHTL8pejw_FSoj3-iS';

// Stripe -> Developers -> API keys -> Publishable key (pk_test_... / pk_live_...).
// Never put the secret key (sk_...) in the app.
const stripePublishableKey =
    'pk_test_51UZUqIIvAxDkcUdtkkweMdTjPLd4xsqm6GIhfjSXaI31zNfs7r8fQdvHgwHtGAHsFrlS7rElzVxzzO6VmSNf1khv001sXszcy1';

// Touch 'n Go eWallet is NOT supported by Stripe. Keep this false until you add
// another provider that supports it (see CHANGES.md), then flip it to true.
const kTngEnabled = false;

// Push notifications when the app is CLOSED (Firebase Cloud Messaging).
// Firebase console -> Project settings -> General -> Your apps -> Android app
// (package name: com.example.nestfinder). Copy these 4 values. These are
// identifiers, not secrets. Leave them empty to keep push switched off: the
// app then still shows alerts live while it is open.
const kFirebaseApiKey =
    'AIzaSyDLBs4lZdt98OOe2L3rYPEqEBMcI0j-KJ0'; // "Web API Key" / current_key in google-services.json
const kFirebaseAppId =
    '1:1036766762497:android:9d2fd52b141f97a6321200'; // 1:1234567890:android:abc123...
const kFirebaseSenderId = '1036766762497'; // Project number, e.g. 1234567890
const kFirebaseProjectId = 'nestfinder-ec344'; // e.g. nestfinder-12345
