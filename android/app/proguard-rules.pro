# WebRTC(통화)는 JNI 로 클래스를 찾으므로 이름을 줄이지 않아요.
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**
# Play 인앱 결제
-keep class com.android.vending.billing.** { *; }
