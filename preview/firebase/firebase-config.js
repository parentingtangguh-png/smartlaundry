/* Konfigurasi publik Firebase Web App Smart Laundry. Jangan simpan service account atau private key di frontend. */
/* Alamat Realtime Database Singapore, sesuai Firebase Console pemilik proyek. */
window.BILAS_FIREBASE_CONFIG = {
  apiKey: 'AIzaSyCwwhNjIZ-EIv5PxTRAtzVtZ1752T0OjzY',
  authDomain: 'smartlaundry-5c0cd.firebaseapp.com',
  databaseURL: 'https://smartlaundry-5c0cd-default-rtdb.asia-southeast1.firebasedatabase.app',
  projectId: 'smartlaundry-5c0cd',
  storageBucket: 'smartlaundry-5c0cd.firebasestorage.app',
  messagingSenderId: '333620061528',
  appId: '1:333620061528:web:f28fc35d45f2752cddb12d'
};

// Set true only after testing AND publishing service-specific RTDB rules.
// Until then, skipped stages are blocked so no transaction is falsely saved.
window.SMART_LAUNDRY_WORKFLOW_RULES_READY = false;
