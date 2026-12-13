// Based on the Microsoft Direct3D 11 tutorial sample.
// Copyright (c) Microsoft Corporation. All rights reserved.

float4 VS(float4 Pos : POSITION) : SV_POSITION
{
    Pos.xy = Pos.xy * float2(0.72f, 0.65f) + float2(0.25f, 0.18f);
    return Pos;
}

float4 PS(float4 Pos : SV_POSITION) : SV_Target
{
    return float4(0.20f, 0.82f, 0.72f, 1.0f);
}
