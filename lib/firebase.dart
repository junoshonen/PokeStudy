// 서버: Daily Anatomy와 같은 Firebase (로그인·게임 세이브만). 약속은 DATA.md
import 'package:firebase_core/firebase_core.dart';

const _webOptions = FirebaseOptions(
  apiKey: 'AIzaSyD1dC8HdBX0dwFErKEI9VBUQk8JkuUlX5E',
  appId: '1:198192584485:web:aef7a9b79d7de143a52ccc',
  messagingSenderId: '198192584485',
  projectId: 'daily-anatomy-3c048',
  authDomain: 'daily-anatomy-3c048.firebaseapp.com',
  storageBucket: 'daily-anatomy-3c048.firebasestorage.app',
);

Future<void> initFirebase() => Firebase.initializeApp(options: _webOptions);
