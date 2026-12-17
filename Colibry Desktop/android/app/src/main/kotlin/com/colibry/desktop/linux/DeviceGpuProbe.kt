package com.colibry.desktop.linux

import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.GLES20
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

/** Short offscreen OpenGL ES render sample on the Android graphics driver. */
internal object DeviceGpuProbe {
    data class Result(val renderer: String, val passesPerSecond: Double)

    suspend fun measure(): Result {
        val job = currentCoroutineContext()
        val display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        check(display != EGL14.EGL_NO_DISPLAY) { "Android did not expose an EGL display" }
        check(EGL14.eglInitialize(display, null, 0, null, 0)) { "EGL initialization failed" }
        var context = EGL14.EGL_NO_CONTEXT
        var surface = EGL14.EGL_NO_SURFACE
        try {
            val configs = arrayOfNulls<EGLConfig>(1)
            val count = IntArray(1)
            val configSpec = intArrayOf(EGL14.EGL_SURFACE_TYPE, EGL14.EGL_PBUFFER_BIT,
                EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT,
                EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8,
                EGL14.EGL_ALPHA_SIZE, 8, EGL14.EGL_NONE)
            check(EGL14.eglChooseConfig(display, configSpec, 0, configs, 0, 1, count, 0) && count[0] > 0) {
                "No offscreen OpenGL ES configuration"
            }
            val config = checkNotNull(configs[0])
            context = EGL14.eglCreateContext(display, config, EGL14.EGL_NO_CONTEXT,
                intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE), 0)
            check(context != EGL14.EGL_NO_CONTEXT) { "Could not create an OpenGL ES context" }
            surface = EGL14.eglCreatePbufferSurface(display, config,
                intArrayOf(EGL14.EGL_WIDTH, SIZE, EGL14.EGL_HEIGHT, SIZE, EGL14.EGL_NONE), 0)
            check(surface != EGL14.EGL_NO_SURFACE && EGL14.eglMakeCurrent(display, surface, surface, context)) {
                "Could not bind the offscreen render surface"
            }

            val renderer = GLES20.glGetString(GLES20.GL_RENDERER) ?: "Unknown OpenGL ES renderer"
            val vertex = compile(GLES20.GL_VERTEX_SHADER, """
                attribute vec2 position;
                void main() { gl_Position = vec4(position, 0.0, 1.0); }
            """.trimIndent())
            val fragment = compile(GLES20.GL_FRAGMENT_SHADER, """
                precision mediump float;
                uniform float phase;
                void main() {
                    vec2 p = gl_FragCoord.xy / 512.0;
                    float a = sin(p.x * 17.0 + phase) * cos(p.y * 13.0 - phase);
                    gl_FragColor = vec4(vec3(a + 1.0, a * a, 1.0 - a) * 0.02, 0.05);
                }
            """.trimIndent())
            val program = GLES20.glCreateProgram()
            GLES20.glAttachShader(program, vertex)
            GLES20.glAttachShader(program, fragment)
            GLES20.glBindAttribLocation(program, 0, "position")
            GLES20.glLinkProgram(program)
            val linked = IntArray(1)
            GLES20.glGetProgramiv(program, GLES20.GL_LINK_STATUS, linked, 0)
            check(linked[0] != 0) { "Benchmark shaders did not link" }
            GLES20.glUseProgram(program)
            val phase = GLES20.glGetUniformLocation(program, "phase")
            val vertices = ByteBuffer.allocateDirect(6 * Float.SIZE_BYTES).order(ByteOrder.nativeOrder()).asFloatBuffer()
            vertices.put(floatArrayOf(-1f, -1f, 3f, -1f, -1f, 3f)).position(0)
            GLES20.glEnableVertexAttribArray(0)
            GLES20.glVertexAttribPointer(0, 2, GLES20.GL_FLOAT, false, 0, vertices)
            GLES20.glViewport(0, 0, SIZE, SIZE)
            GLES20.glBlendFunc(GLES20.GL_ONE, GLES20.GL_ONE)
            GLES20.glEnable(GLES20.GL_BLEND)

            val pixel = ByteBuffer.allocateDirect(4)
            renderBatch(phase, 0, pixel)
            check(GLES20.glGetError() == GLES20.GL_NO_ERROR) { "Android's GPU driver rejected the workload" }
            val start = System.nanoTime()
            var passes = 0
            do {
                job.ensureActive()
                renderBatch(phase, passes, pixel)
                passes += BATCH
            } while (System.nanoTime() - start < 600_000_000L)
            val elapsed = (System.nanoTime() - start).coerceAtLeast(1)
            check(GLES20.glGetError() == GLES20.GL_NO_ERROR) { "Android's GPU driver stopped rendering" }
            return Result(renderer, passes * 1_000_000_000.0 / elapsed)
        } finally {
            EGL14.eglMakeCurrent(display, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
            if (surface != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(display, surface)
            if (context != EGL14.EGL_NO_CONTEXT) EGL14.eglDestroyContext(display, context)
            // Android reference-counts EGL initialization on its default display.
            EGL14.eglTerminate(display)
            EGL14.eglReleaseThread()
        }
    }

    private fun compile(type: Int, source: String): Int {
        val shader = GLES20.glCreateShader(type)
        GLES20.glShaderSource(shader, source)
        GLES20.glCompileShader(shader)
        val status = IntArray(1)
        GLES20.glGetShaderiv(shader, GLES20.GL_COMPILE_STATUS, status, 0)
        check(status[0] != 0) { "Benchmark shader did not compile" }
        return shader
    }

    private fun renderBatch(phase: Int, passes: Int, pixel: ByteBuffer) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
        repeat(BATCH) {
            GLES20.glUniform1f(phase, ((passes + it) % 512) / 32f)
            GLES20.glDrawArrays(GLES20.GL_TRIANGLES, 0, 3)
        }
        // Consume a pixel so the offscreen rendering cannot simply be discarded.
        GLES20.glReadPixels(SIZE / 2, SIZE / 2, 1, 1, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, pixel)
        GLES20.glFinish()
    }

    private const val SIZE = 512
    private const val BATCH = 8
}
