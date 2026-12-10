# MainActivity.kt reaches these audio_service members by reflection to
# change the notification color live — keep R8 from renaming them.
-keepclassmembers class com.ryanheise.audioservice.AudioService {
    static com.ryanheise.audioservice.AudioService instance;
    private com.ryanheise.audioservice.AudioServiceConfig config;
    private void updateNotification();
}
