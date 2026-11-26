# Release builds are shrunk by R8. Keep what is only reached by reflection.

# Room (used by WorkManager, pulled in by ML Kit / Firebase) finds its generated
# database class "<Name>_Impl" by name. Without this the release APK crashed on launch:
#   Failed to create an instance of androidx.work.impl.WorkDatabase
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
