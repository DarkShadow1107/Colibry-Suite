#include <jni.h>
#include <stdint.h>
#include <webrtc/common_audio/vad/include/webrtc_vad.h>

JNIEXPORT jlong JNICALL Java_com_colibry_agent_Native_createVad(JNIEnv *env, jobject self) {
    VadInst *vad = NULL;
    if (WebRtcVad_Create(&vad) != 0) return 0;
    if (WebRtcVad_Init(vad) || WebRtcVad_set_mode(vad, 2)) {
        WebRtcVad_Free(vad);
        return 0;
    }
    return (jlong)(intptr_t)vad;
}

JNIEXPORT jint JNICALL Java_com_colibry_agent_Native_detectSpeech(
        JNIEnv *env, jobject self, jlong handle, jbyteArray frame) {
    int16_t pcm[320];
    if (!handle || !frame || (*env)->GetArrayLength(env, frame) != sizeof(pcm)) return -1;
    (*env)->GetByteArrayRegion(env, frame, 0, sizeof(pcm), (jbyte *)pcm);
    if ((*env)->ExceptionCheck(env)) return -1;
    return WebRtcVad_Process((VadInst *)(intptr_t)handle, 16000, pcm, 320);
}

JNIEXPORT void JNICALL Java_com_colibry_agent_Native_freeVad(JNIEnv *env, jobject self, jlong handle) {
    if (handle) WebRtcVad_Free((VadInst *)(intptr_t)handle);
}
