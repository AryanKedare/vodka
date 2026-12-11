// No-DXR approximation, adapted from makcometp/Larp-GTX (GPL-3.0-or-later).
// Every ray misses. This preserves the surrounding pass's writes, but cannot
// reproduce ray-traced occlusion, reflections or indirect lighting.
#ifndef LARP_NO_RT_STUB_HLSLI
#define LARP_NO_RT_STUB_HLSLI

#ifdef LARP_NO_RT
#define LARP_RTAS_TYPE uint

struct LarpNoRtQuery
{
    uint _unused;
    void TraceRayInline(uint accel, uint flags, uint mask, RayDesc ray) {}
    bool Proceed() { return false; }
    void Abort() {}
    void CommitNonOpaqueTriangleHit() {}
    uint CandidateType() { return 0u; }
    float CandidateTriangleRayT() { return 0.0f; }
    float2 CandidateTriangleBarycentrics() { return float2(0.0f, 0.0f); }
    bool CandidateTriangleFrontFace() { return false; }
    uint CandidateInstanceID() { return 0u; }
    uint CandidateInstanceContributionToHitGroupIndex() { return 0u; }
    uint CandidateGeometryIndex() { return 0u; }
    uint CandidatePrimitiveIndex() { return 0u; }
    uint CommittedStatus() { return 0u; }
    float CommittedRayT() { return 0.0f; }
    float2 CommittedTriangleBarycentrics() { return float2(0.0f, 0.0f); }
    bool CommittedTriangleFrontFace() { return false; }
    uint CommittedInstanceID() { return 0u; }
    uint CommittedInstanceIndex() { return 0u; }
    uint CommittedInstanceContributionToHitGroupIndex() { return 0u; }
    uint CommittedGeometryIndex() { return 0u; }
    uint CommittedPrimitiveIndex() { return 0u; }
    float3x4 CommittedObjectToWorld3x4()
    {
        return float3x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
    }
};

// Position and instance data are read only after a ray hit. Keeping an inert
// type also lets DXC remove those resources from the no-RT binding interface.
struct LarpNoRtBuffer
{
    uint _unused;
    uint Load(uint addr) { return 4294967295u; }
    uint2 Load2(uint addr) { return uint2(0u, 0u); }
    uint3 Load3(uint addr) { return uint3(0u, 0u, 0u); }
    void InterlockedAdd(uint addr, uint value, out uint original) { original = 0u; }
};
#else
#define LARP_RTAS_TYPE RaytracingAccelerationStructure
#endif

#endif
