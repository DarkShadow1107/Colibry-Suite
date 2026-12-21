# Room 2.6.1 looks up this generated class and its no-arg constructor by
# reflection during WorkManager startup. Keeping just the class is insufficient.
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}

# WorkManager persists this class name and constructs the worker reflectively.
-keep class com.colibry.center.UpdateWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
