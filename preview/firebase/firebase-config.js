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

// Set true only AFTER the Owner installs the tested Spark preview RTDB rules.
// Until then, skipping wash/dry is safely blocked rather than risking a failed save.
window.SMART_LAUNDRY_IRONING_RULES_READY = false;
