#pragma once

// Only ggml-opencl translation units include this header. No hard dependency
// on a vendor .so, and no search outside the application's linker namespace.
#define CL_NO_PROTOTYPES
#define CL_TARGET_OPENCL_VERSION GGML_OPENCL_TARGET_VERSION
#define CL_USE_DEPRECATED_OPENCL_1_2_APIS
#include <CL/cl_function_types.h>
#include <dlfcn.h>
#include <cstring>

#define AGENT_CL_API(X) \
    X(clBuildProgram) X(clCreateBuffer) X(clCreateCommandQueue) X(clCreateContext) \
    X(clCreateImage) X(clCreateKernel) X(clCreateProgramWithBinary) X(clCreateProgramWithSource) \
    X(clCreateSubBuffer) X(clEnqueueBarrierWithWaitList) X(clEnqueueCopyBuffer) \
    X(clEnqueueFillBuffer) X(clEnqueueMapBuffer) X(clEnqueueMarkerWithWaitList) \
    X(clEnqueueNDRangeKernel) X(clEnqueueReadBuffer) X(clEnqueueUnmapMemObject) \
    X(clEnqueueWriteBuffer) X(clFinish) X(clFlush) X(clGetDeviceIDs) X(clGetDeviceInfo) \
    X(clGetEventProfilingInfo) X(clGetKernelInfo) X(clGetKernelSubGroupInfo) \
    X(clGetKernelWorkGroupInfo) X(clGetPlatformInfo) X(clGetProgramBuildInfo) \
    X(clGetProgramInfo) X(clReleaseEvent) X(clReleaseKernel) X(clReleaseMemObject) \
    X(clReleaseProgram) X(clSetKernelArg) X(clWaitForEvents)

#define DECLARE_CL(name) inline name##_fn name = nullptr;
AGENT_CL_API(DECLARE_CL)
#undef DECLARE_CL

// ggml probes once, before creating any contexts. Expose a single validated
// Adreno platform or report no devices so the ARM backend stays available.
inline cl_int clGetPlatformIDs(cl_uint count, cl_platform_id *out, cl_uint *total) {
    static const cl_platform_id platform = []() -> cl_platform_id {
        void *lib = dlopen("libOpenCL.so", RTLD_NOW | RTLD_LOCAL);
        if (!lib) return nullptr;
        auto platforms = reinterpret_cast<clGetPlatformIDs_fn>(dlsym(lib, "clGetPlatformIDs"));
        if (!platforms) return nullptr;
#define LOAD_CL(name) if (!(name = reinterpret_cast<name##_fn>(dlsym(lib, #name)))) return nullptr;
        AGENT_CL_API(LOAD_CL)
#undef LOAD_CL
        cl_platform_id p{};
        cl_device_id device{};
        char name[256]{};
        cl_bool compiler = CL_FALSE;
        if (platforms(1, &p, nullptr) != CL_SUCCESS ||
            clGetDeviceIDs(p, CL_DEVICE_TYPE_GPU, 1, &device, nullptr) != CL_SUCCESS ||
            clGetDeviceInfo(device, CL_DEVICE_NAME, sizeof(name), name, nullptr) != CL_SUCCESS ||
            !std::strstr(name, "Adreno") ||
            clGetDeviceInfo(device, CL_DEVICE_COMPILER_AVAILABLE, sizeof(compiler), &compiler, nullptr) != CL_SUCCESS ||
            !compiler) return nullptr;
        return p;
    }();
    if (total) *total = platform ? 1 : 0;
    if (!platform) return CL_DEVICE_NOT_FOUND;
    if (out && count) out[0] = platform;
    return CL_SUCCESS;
}
#undef AGENT_CL_API
